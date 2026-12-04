import XCTest
import Foundation
@testable import MVEEngine

/// V1: ConfigPreset + GameSession (plan docs/plutocracy-save-and-shell-plan.md §5, §6 V1).
final class SessionTests: XCTestCase {

    // Pinned: SHA-256 hex of preset.config.canonicalDump().
    static let defaultDigest = "a94f3f88f2707169a508fbc7d06f1ccc2046e1aa89ec4fe3cd60da4b9de26779"
    static let specV2Digest = "ab4936422c4085483ca62e025ffa28ed4801ac6c21341f2e1b1666d6f6fafd44"

    // MARK: - helpers

    private func lastField(_ line: Data, key: String) -> String? {
        guard let s = String(data: line, encoding: .utf8), let r = s.range(of: "\"\(key)\":\"") else { return nil }
        let rest = s[r.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        return String(rest[rest.startIndex..<end])
    }

    private func goldenLines(_ url: URL) throws -> [Data] {
        let data = try Data(contentsOf: url)
        var out: [Data] = []
        var start = data.startIndex
        for i in data.indices where data[i] == 0x0A {
            out.append(data.subdata(in: start..<i))
            start = i + 1
        }
        return out
    }

    private func replayGolden(dir: String, preset: ConfigPreset, stride step: Int, expect: Int) throws {
        let d = TestPaths.refDir.appendingPathComponent(dir, isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: d.path)
            .filter { $0.hasSuffix(".jsonl") }.sorted()
        XCTAssertEqual(names.count, 600)
        var checked = 0
        var i = 0
        while i < names.count {
            let name = names[i]
            i += step
            guard let (seed, _) = GoldenParityTests.parseName(name) else { return XCTFail("name \(name)") }
            var session = GameSession(seed: seed, preset: preset)
            let lines = try goldenLines(d.appendingPathComponent(name))
            for (k, lb) in lines.enumerated() {
                guard let raw = GoldenParityTests.actionField(lb), let a = Action.parse(raw) else {
                    return XCTFail("\(name):\(k + 1) unparseable action")
                }
                let r = session.apply(a)
                guard case .accepted = r else { return XCTFail("\(name):\(k + 1) rejected \(r)") }
                XCTAssertEqual(session.hash, lastField(lb, key: "state_hash"), "\(name):\(k + 1)")
                XCTAssertEqual(session.actions.count, k + 1)
            }
            XCTAssertEqual(session.state.phase, .runOver, name)
            checked += 1
        }
        XCTAssertEqual(checked, expect)
    }

    /// A short legal prefix: event choice A or B, then finance, then actions, then advance.
    private func playQuarter(_ s: inout GameSession) {
        XCTAssertNotNil(currentCard(s.state))
        if case .rejected = s.apply(.chooseEvent("A")) { _ = s.apply(.chooseEvent("B")) }
        _ = s.apply(.endFinance)
        _ = s.apply(.advance)
    }

    // MARK: - tests

    func testGoldenReplayThroughSessionDefault() throws {
        try replayGolden(dir: "golden", preset: .default, stride: 30, expect: 20)
    }

    func testGoldenReplayThroughSessionSpecV2() throws {
        try replayGolden(dir: "golden_spec_v2", preset: .specV2, stride: 120, expect: 5)
    }

    func testFreshSessionShape() {
        let s = GameSession(seed: 7)
        XCTAssertEqual(s.preset, .default)
        XCTAssertEqual(s.actions, [])
        XCTAssertEqual(s.state, newGame(seed: 7, config: .default))
        XCTAssertEqual(s.hash, stateHash(newGame(seed: 7)))
        XCTAssertNil(s.lastAdvance())
        XCTAssertEqual(GameSession.maxActions, 252)
        XCTAssertEqual(GameSession(seed: 7, preset: .specV2).state, newGame(seed: 7, config: .specV2))
    }

    func testRejectedActionLeavesActionsAndHashUnchanged() {
        var s = GameSession(seed: 3)
        let before = s
        // Wrong phase (event phase), bad choice, malformed-by-range later.
        for bad in [Action.advance, .endFinance, .borrow(1), .chooseEvent("Z")] {
            let r = s.apply(bad)
            guard case .rejected = r else { return XCTFail("\(bad) should be rejected") }
            XCTAssertEqual(s.actions, before.actions)
            XCTAssertEqual(s.hash, before.hash)
            XCTAssertEqual(s, before)
        }
        XCTAssertEqual(s.apply(.advance), .rejected(.wrongPhase))
        // Reason matches reduce.
        let (_, ev) = reduce(before.state, .chooseEvent("Z"))
        XCTAssertEqual(ev, [.rejected(.choiceNotOffered)])
        XCTAssertEqual(s.apply(.chooseEvent("Z")), .rejected(.choiceNotOffered))
        // Mid-game rejection too.
        _ = s.apply(.chooseEvent("B"))
        let mid = s
        XCTAssertEqual(s.apply(.borrow(0)), .rejected(.borrowOutOfRange))
        XCTAssertEqual(s, mid)
    }

    func testApplyingDoesNotMutateReceiver() {
        let s = GameSession(seed: 11)
        let snapshot = s
        let (s2, r) = s.applying(.chooseEvent("B"))
        XCTAssertEqual(s, snapshot)
        XCTAssertEqual(s.actions.count, 0)
        guard case .accepted = r else { return XCTFail("rejected: \(r)") }
        XCTAssertEqual(s2.actions, [.chooseEvent("B")])
        XCTAssertNotEqual(s2.hash, s.hash)
        // Rejection through applying: returned session equals receiver.
        let (s3, r3) = s.applying(.advance)
        XCTAssertEqual(r3, .rejected(.wrongPhase))
        XCTAssertEqual(s3, s)
        // applying then mutating apply agree.
        var m = s
        XCTAssertEqual(m.apply(.chooseEvent("B")), r)
        XCTAssertEqual(m, s2)
    }

    func testApplyEventsEqualReduceEvents() {
        var s = GameSession(seed: 5)
        let (_, ev) = reduce(s.state, .chooseEvent("B"))
        XCTAssertEqual(s.apply(.chooseEvent("B")), .accepted(ev))
    }

    func testLastAdvanceEqualsFreshReduce() {
        var s = GameSession(seed: 9)
        XCTAssertNil(s.lastAdvance())
        playQuarter(&s)
        XCTAssertEqual(s.state.q, 2)
        guard let rec = s.lastAdvance() else { return XCTFail("no lastAdvance") }
        XCTAssertEqual(s.actions.last, .advance)

        // Fresh replay of all but the last action, then reduce the last one.
        let (pre, _) = replay(seed: 9, actions: Array(s.actions.dropLast()), config: .default)
        let (post, events) = reduce(pre, .advance)
        XCTAssertEqual(rec.pre, pre)
        XCTAssertEqual(rec.post, post)
        XCTAssertEqual(rec.events, events)
        XCTAssertEqual(rec.post, s.state)

        // endActions path and persistence across later actions until the next advance.
        let afterFirst = s
        _ = s.apply(.chooseEvent("B"))
        XCTAssertEqual(s.lastAdvance(), afterFirst.lastAdvance())
        _ = s.apply(.endFinance)
        let preEnd = s.state
        XCTAssertEqual(s.apply(.endActions), .accepted(reduce(preEnd, .endActions).1))
        XCTAssertEqual(s.lastAdvance()?.pre, preEnd)
        XCTAssertEqual(s.lastAdvance()?.post, s.state)
    }

    func testSessionMatchesReplay() {
        var s = GameSession(seed: 21)
        for _ in 0..<12 { playQuarter(&s) }
        XCTAssertEqual(s.state.phase, .runOver)
        let (st, _) = replay(seed: 21, actions: s.actions, config: .default)
        XCTAssertEqual(st, s.state)
        XCTAssertEqual(s.hash, stateHash(st))
        // Nothing applies after runOver.
        let h = s.hash
        let n = s.actions.count
        XCTAssertEqual(s.apply(.advance), .rejected(.wrongPhase))
        XCTAssertEqual(s.hash, h)
        XCTAssertEqual(s.actions.count, n)
        XCTAssertLessThanOrEqual(n, GameSession.maxActions)
    }

    func testPresetDigestsDifferAndArePinned() {
        XCTAssertEqual(ConfigPreset.allCases, [.default, .specV2])
        XCTAssertNotEqual(ConfigPreset.default.digest, ConfigPreset.specV2.digest)
        XCTAssertEqual(ConfigPreset.default.digest.count, 64)
        XCTAssertEqual(ConfigPreset.specV2.digest.count, 64)
        XCTAssertEqual(ConfigPreset.default.digest, Self.defaultDigest)
        XCTAssertEqual(ConfigPreset.specV2.digest, Self.specV2Digest)
        XCTAssertEqual(ConfigPreset.default.digest, configDigest(.default))
        XCTAssertEqual(ConfigPreset.default.config, Config.default)
        XCTAssertEqual(ConfigPreset.specV2.config, Config.specV2)
        XCTAssertEqual(ConfigPreset(rawValue: "default"), .default)
        XCTAssertEqual(ConfigPreset(rawValue: "specV2"), .specV2)
        XCTAssertNil(ConfigPreset(rawValue: "x"))
        // Digest is a function of the canonical dump only.
        var c = Config.default
        c.cash0 += 1
        XCTAssertNotEqual(configDigest(c), ConfigPreset.default.digest)
    }
}
