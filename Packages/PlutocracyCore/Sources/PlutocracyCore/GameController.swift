// GameController (plan section 11, "Changes to V5+"). Views never receive a GameSession: the controller owns it
// privately and publishes only screen state, a read-only GameState snapshot, the menus and the last quarter
// summary. `perform` runs the non-mutating `applying`, commits the encoded next session to the store
// synchronously, and only after a successful commit assigns the new session and publishes. A throwing commit
// leaves state and screen content untouched and shows error(code).
import Foundation
import MVEEngine
import Observation

public struct StartInfo: Equatable, Sendable {
    /// Case name of the SaveError/StoreError that stopped a restore (never file text), or nil.
    public var restoreFailureCode: String?
    public init(restoreFailureCode: String? = nil) { self.restoreFailureCode = restoreFailureCode }
}

public struct RunOverInfo: Equatable, Sendable {
    public var score: Int
    public var status: RunStatus
    public var quarter: Int
    public var finalHash: String
}

public enum Screen: Equatable, Sendable {
    case start(StartInfo)
    case event
    case finance
    case actions
    case quarterSummary
    case runOver(RunOverInfo)
    case error(String)
}

@Observable
@MainActor
public final class GameController {
    public private(set) var screen: Screen = .start(StartInfo())
    /// Read-only state of the current run (no deck, seed or rng: those are module-internal in the engine).
    public private(set) var snapshot: GameState?
    public private(set) var legal: LegalActions?
    public private(set) var currentHash: String?
    public private(set) var actionCount = 0
    /// Present only while the quarter summary screen is up.
    public private(set) var summary: AdvanceRecord?
    /// Events of the last accepted action.
    public private(set) var lastEvents: [Event] = []
    public private(set) var lastRejection: RejectReason?
    /// True while a commit is in flight; `perform` ignores input then (double-tap safe).
    public private(set) var isCommitting = false
    public var inputEnabled: Bool { !isCommitting }

    /// The last accepted advance/endActions of the current run (nil before the first). For tests and presenters.
    public var lastAdvance: AdvanceRecord? { session?.lastAdvance() }

    @ObservationIgnored private var session: GameSession?
    @ObservationIgnored private let store: any SaveStore
    @ObservationIgnored private let history: any RunHistoryStore
    @ObservationIgnored private let seedProvider: () -> UInt64
    @ObservationIgnored private let clock: () -> Int
    @ObservationIgnored private var screenBeforeError: Screen?
    @ObservationIgnored private var needsFinalize = false

    public init(
        store: any SaveStore,
        history: any RunHistoryStore,
        seedProvider: @escaping () -> UInt64 = {
            var g = SystemRandomNumberGenerator()
            return UInt64.random(in: UInt64.min...UInt64.max, using: &g)
        },
        clock: @escaping () -> Int = { Int(Date().timeIntervalSince1970) }
    ) {
        self.store = store
        self.history = history
        self.seedProvider = seedProvider
        self.clock = clock
    }

    // MARK: Launch

    /// True when the store holds a current save (also when it exists but cannot be read, so Resume can surface
    /// the error). Never mutates anything.
    public var hasSave: Bool {
        do { return try store.load() != nil } catch { return true }
    }

    /// Loads the current save. Missing: start screen. Corrupt: quarantined, start screen with the code only.
    public func resume() {
        guard !isCommitting else { return }
        let data: Data?
        do { data = try store.load() } catch {
            clearRun()
            screen = .start(StartInfo(restoreFailureCode: errorCode(error)))
            return
        }
        guard let data else {
            clearRun()
            screen = .start(StartInfo())
            return
        }
        switch SaveCodec.decode(utf8: Array(data)) {
        case .failure(let e):
            clearRun()
            try? store.quarantineCurrent()
            screen = .start(StartInfo(restoreFailureCode: errorCode(e)))
        case .success(let s):
            install(s)
            if s.state.phase == .runOver {
                needsFinalize = true
                tryFinalize(s)  // repairs a kill between history write and delete; idempotent
            }
            if SaveRules.endsQuarter(s) {
                summary = s.lastAdvance()
                screen = .quarterSummary
            } else {
                screen = phaseScreen(s)
            }
        }
    }

    // MARK: Commands

    /// Starts a run. The seed is in the first save (header, 0 actions) before the Q1 card is shown. An existing
    /// in-progress save is recorded as abandoned first.
    public func newRun() {
        guard !isCommitting else { return }
        isCommitting = true
        defer { isCommitting = false }
        do {
            try discardExistingSave()
            let s = GameSession(seed: seedProvider())
            try store.commit(SaveCodec.encode(s))
            install(s)
            screen = phaseScreen(s)
        } catch {
            fail(error)
        }
    }

    public func abandon() {
        guard !isCommitting, let s = session, s.state.phase != .runOver else { return }
        isCommitting = true
        defer { isCommitting = false }
        do {
            try history.upsert(record(s, abandoned: true))
            try store.deleteCurrent()
            clearRun()
            screen = .start(StartInfo())
        } catch {
            fail(error)
        }
    }

    public func perform(_ action: Action) {
        guard !isCommitting, let s = session else { return }
        switch screen {
        case .event, .finance, .actions: break
        default: return
        }
        isCommitting = true
        defer { isCommitting = false }
        let (next, result) = s.applying(action)
        guard case .accepted(let events) = result else {
            if case .rejected(let r) = result { lastRejection = r }
            return  // rejected actions are never logged or committed
        }
        do {
            try store.commit(SaveCodec.encode(next))
        } catch {
            fail(error)  // nothing assigned, nothing published
            return
        }
        lastRejection = nil
        install(next)
        lastEvents = events
        if SaveRules.endsQuarter(next) {
            summary = next.lastAdvance()
            if next.state.phase == .runOver {
                needsFinalize = true
                tryFinalize(next)
            }
            screen = .quarterSummary
        } else {
            screen = phaseScreen(next)
        }
    }

    public func dismissSummary() {
        guard !isCommitting, case .quarterSummary = screen, let s = session else { return }
        if needsFinalize {
            do { try finalize(s); needsFinalize = false } catch { fail(error); return }
        }
        summary = nil
        screen = phaseScreen(s)
    }

    /// Leaves the error screen, back to what was showing (state was never changed by the failure).
    public func dismissError() {
        guard case .error = screen else { return }
        screen = screenBeforeError ?? .start(StartInfo())
        screenBeforeError = nil
    }

    /// From the run-over screen back to the start screen.
    public func returnToStart() {
        guard case .runOver = screen else { return }
        clearRun()
        screen = .start(StartInfo())
    }

    // MARK: Internals

    private func install(_ s: GameSession) {
        session = s
        snapshot = s.state
        legal = s.legal
        currentHash = s.hash
        actionCount = s.actions.count
        summary = nil
        lastEvents = []
    }

    private func clearRun() {
        session = nil
        snapshot = nil
        legal = nil
        currentHash = nil
        actionCount = 0
        summary = nil
        lastEvents = []
        needsFinalize = false
    }

    private func fail(_ error: Error) {
        if case .error = screen {} else { screenBeforeError = screen }
        screen = .error(errorCode(error))
    }

    private func phaseScreen(_ s: GameSession) -> Screen {
        switch s.state.phase {
        case .event: return .event
        case .finance: return .finance
        case .actions: return .actions
        case .runOver: return .runOver(runOverInfo(s))
        case .aiRivals, .settlement, .heatDoj: return .error("unobservablePhase")
        }
    }

    private func status(_ s: GameSession) -> RunStatus {
        if s.state.indicted != 0 { return .indicted }
        if s.state.bankrupt != 0 { return .bankrupt }
        return .completed
    }

    private func runOverInfo(_ s: GameSession) -> RunOverInfo {
        RunOverInfo(score: s.state.score, status: status(s), quarter: s.state.q, finalHash: s.hash)
    }

    private func record(_ s: GameSession, abandoned: Bool) -> RunRecord {
        RunRecord(
            finalHash: s.hash, score: s.state.score, status: abandoned ? .abandoned : status(s),
            quarter: s.state.q, endedAt: clock(), abandoned: abandoned)
    }

    /// (1) upsert history keyed by finalHash, (2) delete current.save. Each step is idempotent.
    private func finalize(_ s: GameSession) throws {
        try history.upsert(record(s, abandoned: false))
        try store.deleteCurrent()
    }

    private func tryFinalize(_ s: GameSession) {
        do { try finalize(s); needsFinalize = false } catch { /* retried on dismissSummary and next launch */ }
    }

    /// Before starting a new run: whatever is on disk is archived (valid: history + delete; invalid: quarantine).
    private func discardExistingSave() throws {
        guard let data = try store.load() else { return }
        switch SaveCodec.decode(utf8: Array(data)) {
        case .success(let old):
            if old.state.phase == .runOver {
                try finalize(old)
            } else {
                try history.upsert(record(old, abandoned: true))
                try store.deleteCurrent()
            }
        case .failure:
            try store.quarantineCurrent()
        }
    }
}
