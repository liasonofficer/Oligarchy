// Save/resume wrapper (plan docs/plutocracy-save-and-shell-plan.md §5, milestone V1). Additive: no rule code.
// Integers only; no Foundation (the digest function lives in StateHash.swift).

/// Named, versioned rule configurations a saved run can refer to by id.
public enum ConfigPreset: String, Sendable, CaseIterable {
    case `default`
    case specV2

    public var config: Config {
        switch self {
        case .default: return Config.default
        case .specV2: return Config.specV2
        }
    }

    /// SHA-256 hex of `config.canonicalDump()`.
    public var digest: String { configDigest(config) }
}

public enum ApplyResult: Sendable, Equatable {
    case accepted([Event])
    case rejected(RejectReason)
}

/// State before and after one `advance`/`endActions` and the events it produced.
public struct AdvanceRecord: Sendable, Equatable {
    public let pre: GameState
    public let post: GameState
    public let events: [Event]
}

/// A run: seed + preset + the accepted-action log, and the state those actions produce. Rejected actions are
/// never logged and never change anything.
public struct GameSession: Sendable, Equatable {
    public static let maxActions = 252

    public private(set) var state: GameState
    public private(set) var actions: [Action]
    public let preset: ConfigPreset
    private var lastAdvanceRecord: AdvanceRecord?

    public init(seed: UInt64, preset: ConfigPreset = .default) {
        self.state = newGame(seed: seed, config: preset.config)
        self.actions = []
        self.preset = preset
        self.lastAdvanceRecord = nil
    }

    /// Non-mutating apply (commit-before-publish): the receiver is untouched; on rejection the returned session
    /// equals the receiver.
    public func applying(_ a: Action) -> (GameSession, ApplyResult) {
        var copy = self
        let r = copy.apply(a)
        return (copy, r)
    }

    @discardableResult
    public mutating func apply(_ a: Action) -> ApplyResult {
        let (next, events) = reduce(state, a)
        if let first = events.first, case .rejected(let reason) = first {
            return .rejected(reason)
        }
        switch a {
        case .advance, .endActions:
            lastAdvanceRecord = AdvanceRecord(pre: state, post: next, events: events)
        default:
            break
        }
        state = next
        actions.append(a)
        return .accepted(events)
    }

    public var hash: String { stateHash(state) }

    /// The most recent accepted `advance`/`endActions` (kept until the next one); nil before the first.
    public func lastAdvance() -> AdvanceRecord? { lastAdvanceRecord }
}
