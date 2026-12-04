import Foundation
import MVEEngine
import XCTest
@testable import PlutocracyCore

final class FileSaveStoreTests: XCTestCase {
    private var dir: URL!
    override func setUp() { dir = tempDir() }
    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func session(_ n: Int, seed: UInt64 = 9) throws -> GameSession {
        var s = GameSession(seed: seed)
        let script: [Action] = [.chooseEvent("A"), .endFinance, .lobby(2000), .endActions]
        for a in script.prefix(n) { s = s.applying(a).0 }
        return s
    }

    func testAtomicReplaceLeavesNoTempAndLatestWins() throws {
        let store = FileSaveStore(directory: dir)
        XCTAssertNil(try store.load())
        try store.commit(SaveCodec.encode(try session(0)))
        try store.commit(SaveCodec.encode(try session(2)))
        let data = try XCTUnwrap(try store.load())
        XCTAssertEqual(String(decoding: data, as: UTF8.self), SaveCodec.encode(try session(2)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("current.save.tmp").path))
        // A stale garbage temp file from a crash never affects load, and the next commit replaces it.
        try Data("garbage".utf8).write(to: dir.appendingPathComponent("current.save.tmp"))
        XCTAssertEqual(try store.load(), data)
        try store.commit(SaveCodec.encode(try session(3)))
        XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("current.save.tmp").path))
    }

    func testAdvanceCommitUsesStrongPathAndSucceeds() throws {
        let g = try Fixtures.dojHitGame().0
        var s = GameSession(seed: g.seed)
        for a in g.actions { s = s.applying(a).0; if a == .advance { break } }
        XCTAssertEqual(s.actions.last, .advance)
        let other = FileSaveStore(directory: dir)
        // build up incrementally so every commit extends the last one
        var t = GameSession(seed: g.seed)
        try other.commit(SaveCodec.encode(t))
        for a in g.actions {
            t = t.applying(a).0
            try other.commit(SaveCodec.encode(t))
            if a == .advance { break }
        }
        XCTAssertEqual(String(decoding: try XCTUnwrap(try other.load()), as: UTF8.self), SaveCodec.encode(s))
    }

    func testExtendsCheckOnDecodedActionsNotBytes() throws {
        let store = FileSaveStore(directory: dir)
        let s2 = try session(2)
        // Non-canonical committed file: usePower-free here, so use a 1-arg-equivalent difference instead:
        // same actions, but written with extra spaces after commas (loads, equal when decoded).
        let canonical = SaveCodec.encode(s2)
        let loose = canonical.replacingOccurrences(of: ",", with: ", ")
        XCTAssertNotEqual(loose, canonical)
        guard case .success(let looseSession) = SaveCodec.decode(loose) else {
            return XCTFail("non-canonical spacing should load")
        }
        XCTAssertEqual(looseSession, s2)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data(loose.utf8).write(to: dir.appendingPathComponent("current.save"))
        // Canonical text of the same log is accepted (equal decoded log), and so is a longer log.
        try store.commit(canonical)
        try store.commit(SaveCodec.encode(try session(3)))
    }

    func testDifferentLogRejectedAndFileUntouched() throws {
        let store = FileSaveStore(directory: dir)
        try store.commit(SaveCodec.encode(try session(3)))
        let before = try store.load()
        // Shorter log (a rollback to before the DOJ roll): rejected.
        XCTAssertThrowsError(try store.commit(SaveCodec.encode(try session(2)))) {
            XCTAssertEqual($0 as? StoreError, .notExtending)
        }
        // Different seed, same action count: rejected.
        XCTAssertThrowsError(try store.commit(SaveCodec.encode(try session(3, seed: 10)))) {
            XCTAssertEqual($0 as? StoreError, .notExtending)
        }
        // Same seed, different first action: rejected.
        var alt = GameSession(seed: 9)
        for a in [Action.chooseEvent("B"), .endFinance, .lobby(2000)] { alt = alt.applying(a).0 }
        XCTAssertEqual(alt.actions.count, 3)
        XCTAssertThrowsError(try store.commit(SaveCodec.encode(alt))) {
            XCTAssertEqual($0 as? StoreError, .notExtending)
        }
        // Garbage text: invalidSave.
        XCTAssertThrowsError(try store.commit("nonsense\n")) { XCTAssertEqual($0 as? StoreError, .invalidSave) }
        XCTAssertEqual(try store.load(), before)
    }

    func testQuarantineNamedByUTCStampAndNoPrevFile() throws {
        let store = FileSaveStore(directory: dir, clock: { 1_700_000_000 })
        try store.commit(SaveCodec.encode(try session(1)))
        try store.quarantineCurrent()
        XCTAssertNil(try store.load())
        let names = try FileManager.default.contentsOfDirectory(atPath: store.quarantineDirectory.path)
        XCTAssertEqual(names, ["20231114T221320Z.save"])
        // Same second again: suffixed, never overwritten.
        try store.commit(SaveCodec.encode(try session(1)))
        try store.quarantineCurrent()
        let again = try FileManager.default.contentsOfDirectory(atPath: store.quarantineDirectory.path).sorted()
        XCTAssertEqual(again, ["20231114T221320Z-1.save", "20231114T221320Z.save"])
        let top = try FileManager.default.contentsOfDirectory(atPath: dir.path)
        XCTAssertFalse(top.contains { $0.hasSuffix(".prev") })
    }

    func testUTCStampKnownValues() {
        XCTAssertEqual(utcStamp(0), "19700101T000000Z")
        XCTAssertEqual(utcStamp(951_782_400), "20000229T000000Z")
        XCTAssertEqual(utcStamp(1_700_000_000), "20231114T221320Z")
    }

    func testDeleteIsIdempotent() throws {
        let store = FileSaveStore(directory: dir)
        try store.deleteCurrent()
        try store.commit(SaveCodec.encode(try session(1)))
        try store.deleteCurrent()
        try store.deleteCurrent()
        XCTAssertNil(try store.load())
    }

    func testHistoryUpsertKeyedByHashCapAndFile() throws {
        func rec(_ h: String, _ score: Int = 1) -> RunRecord {
            RunRecord(finalHash: h, score: score, status: .completed, quarter: 12, endedAt: 5, abandoned: false)
        }
        var list: [RunRecord] = []
        for i in 0..<105 { list = RunHistory.upserting(list, rec("h\(i)")) }
        XCTAssertEqual(list.count, 100)
        XCTAssertEqual(list.first?.finalHash, "h5")
        list = RunHistory.upserting(list, rec("h50", 99))
        XCTAssertEqual(list.count, 100)
        XCTAssertEqual(list.first { $0.finalHash == "h50" }?.score, 99)

        let h = FileRunHistoryStore(url: dir.appendingPathComponent("history.json"))
        XCTAssertEqual(try h.records(), [])
        try h.upsert(rec("a")); try h.upsert(rec("a", 3)); try h.upsert(rec("b"))
        XCTAssertEqual(try h.records().map(\.finalHash), ["a", "b"])
        XCTAssertEqual(try h.records()[0].score, 3)
        try Data("not json".utf8).write(to: h.url)
        XCTAssertThrowsError(try h.records())
        try h.upsert(rec("c"))
        XCTAssertEqual(try h.records().map(\.finalHash), ["c"])
    }
}
