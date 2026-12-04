import Foundation
import MVEEngine
import Observation
import XCTest
@testable import PlutocracyCore

@MainActor
final class ControllerTests: XCTestCase {
    private var dir: URL!
    override func setUp() { dir = tempDir() }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    func testHasSaveReflectsStore() {
        let c = makeController(FileSaveStore(directory: dir), seed: 7)
        XCTAssertFalse(c.hasSave)
        c.newRun()
        XCTAssertTrue(c.hasSave)
        let m = makeController(MemorySaveStore(), seed: 7)
        XCTAssertFalse(m.hasSave)
        m.newRun()
        XCTAssertTrue(m.hasSave)
    }

    // MARK: (a) anti-scum

    func testAntiScumCommitBeforePublishAndResumeAtPostAdvance() throws {
        let (g, hitIndex) = try Fixtures.dojHitGame()
        let spy = SpyStore(FileSaveStore(directory: dir))
        let c = makeController(spy, seed: g.seed)
        c.newRun()
        XCTAssertEqual(c.screen, .event)
        XCTAssertTrue(play(c, g.actions[0..<hitIndex]))
        let preHash = try XCTUnwrap(c.currentHash)

        var published: [String] = []
        spy.log = []
        spy.onCommit = { [unowned c] in
            published.append("commit-start")
            if case .quarterSummary = c.screen { XCTFail("summary published before commit") }
        }
        func watch() {
            withObservationTracking({ _ = c.screen }, onChange: {
                MainActor.assumeIsolated { published.append("screen-willChange(commits=\(spy.log.filter { $0 == "commit" }.count))") }
            })
        }
        watch()
        c.perform(g.actions[hitIndex])
        XCTAssertEqual(c.screen, .quarterSummary)
        XCTAssertEqual(published, ["commit-start", "screen-willChange(commits=1)"])
        XCTAssertNotEqual(c.currentHash, preHash)
        let rec = try XCTUnwrap(c.summary)
        XCTAssertTrue(rec.events.contains { if case .dojRoll(_, _, true) = $0 { return true } else { return false } })
        let postHash = try XCTUnwrap(c.currentHash)

        // Kill: drop the controller, rebuild from the same directory.
        let c2 = makeController(FileSaveStore(directory: dir), seed: 1)
        c2.resume()
        XCTAssertEqual(c2.screen, .quarterSummary)
        XCTAssertEqual(c2.currentHash, postHash)
        XCTAssertEqual(c2.summary, rec)
    }

    // MARK: (b) throwing commit

    func testThrowingCommitOnAdvanceChangesNothing() throws {
        let (g, hitIndex) = try Fixtures.dojHitGame()
        let store = MemorySaveStore()
        let c = makeController(store, seed: g.seed)
        c.newRun()
        XCTAssertTrue(play(c, g.actions[0..<hitIndex]))
        XCTAssertEqual(c.screen, .actions)
        let hash = c.currentHash, snap = c.snapshot, last = c.lastAdvance, events = c.lastEvents
        let disk = store.current
        store.failureHook = { if $0 == .commit { throw StoreError.writeFailed } }
        c.perform(.advance)
        XCTAssertEqual(c.screen, .error("writeFailed"))
        XCTAssertEqual(c.currentHash, hash)
        XCTAssertEqual(c.snapshot, snap)
        XCTAssertEqual(c.lastAdvance, last)
        XCTAssertEqual(c.lastEvents, events)
        XCTAssertNil(c.summary)
        XCTAssertEqual(store.current, disk)
        // Input is refused on the error screen, then recovers and retries.
        c.perform(.advance)
        XCTAssertEqual(c.currentHash, hash)
        store.failureHook = nil
        c.dismissError()
        XCTAssertEqual(c.screen, .actions)
        c.perform(.advance)
        XCTAssertEqual(c.screen, .quarterSummary)
    }

    func testErrorShowsCaseNameOnlyForStoreAndSaveErrors() {
        XCTAssertEqual(errorCode(SaveError.rulesMismatch("SECRET")), "rulesMismatch")
        XCTAssertEqual(errorCode(SaveError.rejectedAction(line: 3, .wrongPhase)), "rejectedAction")
        XCTAssertEqual(errorCode(SaveError.unknownPreset(String(repeating: "x", count: 100))), "unknownPreset")
        XCTAssertEqual(errorCode(NSError(domain: "secret path /Users/x", code: 1)), "storeFailure")
    }

    func testDoubleTapDuringCommitIsIgnored() throws {
        let store = MemorySaveStore()
        let c = makeController(store)
        c.newRun()
        var reentered = false
        store.failureHook = { [unowned c] op in
            guard op == .commit, !reentered else { return }
            reentered = true
            XCTAssertFalse(c.inputEnabled)
            c.perform(.chooseEvent("B"))  // a second tap while the first commit is in flight
        }
        c.perform(.chooseEvent("A"))
        XCTAssertEqual(c.actionCount, 1)
        XCTAssertEqual(store.log.filter { $0.hasPrefix("commit:") }, ["commit:0", "commit:1"])
        XCTAssertTrue(c.inputEnabled)
    }

    func testRejectedActionIsNotLoggedOrCommitted() {
        let store = MemorySaveStore()
        let c = makeController(store)
        c.newRun()
        let before = store.log
        c.perform(.advance)  // wrong phase
        XCTAssertNotNil(c.lastRejection)
        XCTAssertEqual(store.log, before)
        XCTAssertEqual(c.actionCount, 0)
        XCTAssertEqual(c.screen, .event)
    }

    // MARK: (c) kill/resume at each row of section 4

    private func resumed(_ dir: URL) -> GameController {
        let c = makeController(FileSaveStore(directory: dir), seed: 12345)
        c.resume()
        return c
    }

    func testKillRowNewRunHeaderOnlySameSeedSameCard() throws {
        let c = makeController(FileSaveStore(directory: dir), seed: 424242)
        c.newRun()
        let text = String(decoding: try XCTUnwrap(try FileSaveStore(directory: dir).load()), as: UTF8.self)
        XCTAssertEqual(text.split(separator: "\n").count, 1)
        XCTAssertTrue(text.contains("\"424242\""), "seed is in the first save before the Q1 card is shown")
        let card = c.legal?.event?.card
        let r = resumed(dir)
        XCTAssertEqual(r.screen, .event)
        XCTAssertEqual(r.currentHash, c.currentHash)
        XCTAssertEqual(r.legal?.event?.card, card)
        XCTAssertNil(r.summary)
    }

    func testKillRowsMidPhaseAndNextQuarter() throws {
        let (g, hitIndex) = try Fixtures.dojHitGame()
        let c = makeController(FileSaveStore(directory: dir), seed: g.seed)
        c.newRun()
        // mid finance: after chooseEvent
        XCTAssertTrue(play(c, g.actions[0..<1]))
        var r = resumed(dir)
        XCTAssertEqual(r.screen, .finance)
        XCTAssertEqual(r.currentHash, c.currentHash)
        XCTAssertNil(r.summary)
        // mid actions
        let endFinance = try XCTUnwrap(g.actions.firstIndex(of: .endFinance))
        XCTAssertTrue(play(c, g.actions[1...endFinance]))
        r = resumed(dir)
        XCTAssertEqual(r.screen, .actions)
        XCTAssertEqual(r.currentHash, c.currentHash)
        // right after an advance: summary (also the row "event card shown, no choice": last action is advance)
        let firstAdvance = try XCTUnwrap(g.actions.firstIndex(of: .advance))
        XCTAssertTrue(play(c, g.actions[(endFinance + 1)...firstAdvance]))
        r = resumed(dir)
        XCTAssertEqual(r.screen, .quarterSummary)
        XCTAssertEqual(r.summary, c.summary)
        r.dismissSummary()
        XCTAssertEqual(r.screen, .event)
        XCTAssertEqual(r.legal?.event?.card, c.legal?.event?.card)
        // Next quarter, mid finance: NO summary.
        c.dismissSummary()
        XCTAssertTrue(play(c, g.actions[(firstAdvance + 1)..<(firstAdvance + 2)]))
        XCTAssertEqual(c.screen, .finance)
        r = resumed(dir)
        XCTAssertEqual(r.screen, .finance)
        XCTAssertNil(r.summary)
        XCTAssertEqual(r.currentHash, c.currentHash)
        _ = hitIndex
    }

    func testKillRowDuringWriteOfAdvanceOldFile() throws {
        let g = try Fixtures.game(Fixtures.names()[0])
        let advance = try XCTUnwrap(g.actions.firstIndex(of: .advance))
        let store = FileSaveStore(directory: dir)
        let c = makeController(store, seed: g.seed)
        c.newRun()
        XCTAssertTrue(play(c, g.actions[0..<advance]))
        let preHash = c.currentHash
        // The write of advance fails (old file stays), then the process dies.
        let failing = FailingCommitStore(store)
        let c1 = makeController(failing, seed: g.seed)
        c1.resume()
        failing.fail = true
        c1.perform(.advance)
        XCTAssertEqual(c1.screen, .error("writeFailed"))
        let r = resumed(dir)
        XCTAssertEqual(r.screen, .actions)
        XCTAssertEqual(r.currentHash, preHash)
        XCTAssertNil(r.summary)
    }

    func testKillRowRunOverBeforeHistoryWriteAndBetweenSteps() throws {
        let g = try Fixtures.runOverGame()
        let last = g.actions.count - 1
        // 1) kill with the history write failing: save still on disk.
        let hist = MemoryRunHistoryStore()
        let c = makeController(FileSaveStore(directory: dir), history: hist, seed: g.seed)
        c.newRun()
        XCTAssertTrue(play(c, g.actions[0..<last]))
        hist.failureHook = { if $0 == .upsert { throw StoreError.historyWriteFailed } }
        c.perform(g.actions[last])
        XCTAssertEqual(c.screen, .quarterSummary)
        XCTAssertEqual(hist.list.count, 0)
        XCTAssertNotNil(try FileSaveStore(directory: dir).load())
        // launch: finalize, then summary, then run-over screen
        hist.failureHook = nil
        let c2 = makeController(FileSaveStore(directory: dir), history: hist, seed: 1)
        c2.resume()
        XCTAssertEqual(hist.list.count, 1)
        XCTAssertNil(try FileSaveStore(directory: dir).load())
        XCTAssertEqual(c2.screen, .quarterSummary)
        c2.dismissSummary()
        guard case .runOver(let info) = c2.screen else { return XCTFail("expected runOver, got \(c2.screen)") }
        XCTAssertEqual(info.finalHash, hist.list[0].finalHash)
    }

    // MARK: (e) finalize idempotent

    func testRunOverFinalizeIdempotentAfterKillBetweenSteps() throws {
        let g = try Fixtures.runOverGame()
        let last = g.actions.count - 1
        let hist = MemoryRunHistoryStore()
        let mem = MemorySaveStore()
        let c = makeController(mem, history: hist, seed: g.seed)
        c.newRun()
        XCTAssertTrue(play(c, g.actions[0..<last]))
        // Step 1 (history) succeeds, step 2 (delete) fails: simulated kill between the steps.
        mem.failureHook = { if $0 == .deleteCurrent { throw StoreError.deleteFailed } }
        c.perform(g.actions[last])
        XCTAssertEqual(hist.list.count, 1)
        XCTAssertNotNil(mem.current)
        // Relaunch repeatedly: still exactly one record, and the save is gone.
        mem.failureHook = nil
        for _ in 0..<3 {
            let again = makeController(mem, history: hist, seed: 1)
            again.resume()
            XCTAssertEqual(hist.list.count, 1)
            XCTAssertNil(mem.current)
        }
        let rec = hist.list[0]
        XCTAssertFalse(rec.abandoned)
        XCTAssertEqual(rec.endedAt, 1_700_000_000)
        XCTAssertEqual(rec.quarter, c.snapshot?.q)
        XCTAssertEqual(rec.score, c.snapshot?.score)
    }

    func testDismissSummaryRetriesFinalizeAndErrorIsRecoverable() throws {
        let g = try Fixtures.runOverGame()
        let last = g.actions.count - 1
        let hist = MemoryRunHistoryStore()
        let mem = MemorySaveStore()
        let c = makeController(mem, history: hist, seed: g.seed)
        c.newRun()
        XCTAssertTrue(play(c, g.actions[0..<last]))
        hist.failureHook = { _ in throw StoreError.historyWriteFailed }
        c.perform(g.actions[last])
        c.dismissSummary()
        XCTAssertEqual(c.screen, .error("historyWriteFailed"))
        hist.failureHook = nil
        c.dismissError()
        XCTAssertEqual(c.screen, .quarterSummary)
        c.dismissSummary()
        XCTAssertEqual(hist.list.count, 1)
        XCTAssertNil(mem.current)
        guard case .runOver = c.screen else { return XCTFail("expected runOver") }
        c.returnToStart()
        XCTAssertEqual(c.screen, .start(StartInfo()))
        XCTAssertNil(c.snapshot)
    }

    // MARK: (d) corrupt file

    func testCorruptFileQuarantinedAndStartShowsCodeOnly() throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let marker = "SECRET-PAYLOAD-\(UUID().uuidString)"
        let good = SaveCodec.encode(GameSession(seed: 5))
        let bad = good.replacingOccurrences(of: "\"2.2\"", with: "\"\(marker)\"")
        try Data(bad.utf8).write(to: dir.appendingPathComponent("current.save"))
        let store = FileSaveStore(directory: dir, clock: { 1_700_000_000 })
        let c = makeController(store)
        c.resume()
        XCTAssertEqual(c.screen, .start(StartInfo(restoreFailureCode: "rulesMismatch")))
        XCTAssertFalse("\(c.screen)".contains(marker))
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("current.save").path))
        let q = try FileManager.default.contentsOfDirectory(atPath: store.quarantineDirectory.path)
        XCTAssertEqual(q, ["20231114T221320Z.save"])
        XCTAssertEqual(try String(contentsOf: store.quarantineDirectory.appendingPathComponent(q[0]), encoding: .utf8), bad)
        // New run is then possible.
        c.newRun()
        XCTAssertEqual(c.screen, .event)
    }

    func testGarbageFileCodes() throws {
        for (bytes, code) in [(Data(), "empty"), (Data("hello\n".utf8), "badHeader"), (Data("[1]\r\n".utf8), "badLineFormat")] {
            let mem = MemorySaveStore(current: bytes)
            let c = makeController(mem)
            c.resume()
            XCTAssertEqual(c.screen, .start(StartInfo(restoreFailureCode: code)), "\(code)")
            XCTAssertNil(mem.current)
            XCTAssertEqual(mem.quarantined.count, 1)
        }
    }

    // MARK: New run / abandon

    func testNewRunOverExistingSaveAbandonsIt() throws {
        let mem = MemorySaveStore()
        let hist = MemoryRunHistoryStore()
        var seeds: [UInt64] = [11, 22]
        let c = GameController(store: mem, history: hist, seedProvider: { seeds.removeFirst() }, clock: { 5 })
        c.newRun()
        c.perform(.chooseEvent("A"))
        let firstHash = c.currentHash
        c.newRun()
        XCTAssertEqual(c.screen, .event)
        XCTAssertEqual(hist.list.count, 1)
        XCTAssertTrue(hist.list[0].abandoned)
        XCTAssertEqual(hist.list[0].status, .abandoned)
        XCTAssertEqual(hist.list[0].finalHash, firstHash)
        XCTAssertEqual(c.actionCount, 0)
    }

    func testAbandonRecordsAndDeletes() {
        let mem = MemorySaveStore()
        let hist = MemoryRunHistoryStore()
        let c = makeController(mem, history: hist)
        c.newRun()
        c.perform(.chooseEvent("A"))
        c.abandon()
        XCTAssertEqual(c.screen, .start(StartInfo()))
        XCTAssertNil(mem.current)
        XCTAssertEqual(hist.list.count, 1)
        XCTAssertEqual(hist.list[0].endedAt, 1_700_000_000)
        c.resume()
        XCTAssertEqual(c.screen, .start(StartInfo()))
    }

    func testNewRunCommitFailureShowsErrorAndStaysRecoverable() {
        let mem = MemorySaveStore()
        mem.failureHook = { if $0 == .commit { throw StoreError.writeFailed } }
        let c = makeController(mem)
        c.newRun()
        XCTAssertEqual(c.screen, .error("writeFailed"))
        XCTAssertNil(c.snapshot)
        mem.failureHook = nil
        c.dismissError()
        XCTAssertEqual(c.screen, .start(StartInfo()))
    }
}

/// Wraps a store; commits fail while `fail` is set (nothing reaches the inner store).
final class FailingCommitStore: SaveStore {
    let inner: SaveStore
    var fail = false
    init(_ inner: SaveStore) { self.inner = inner }
    func load() throws -> Data? { try inner.load() }
    func commit(_ text: String) throws { if fail { throw StoreError.writeFailed }; try inner.commit(text) }
    func deleteCurrent() throws { try inner.deleteCurrent() }
    func quarantineCurrent() throws { try inner.quarantineCurrent() }
}
