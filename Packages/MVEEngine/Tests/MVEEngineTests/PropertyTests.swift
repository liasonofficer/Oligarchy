import XCTest
import Foundation
@testable import MVEEngine

/// P1-P5 and P7 property tests (spec 9.2) over seeded random-play games. P6 (termination and bounds) is
/// checked by the same games. P8 lives in GoldenParityTests. Port of tools/mve_ref/tests/test_properties.py.
///
/// Game seeds and player seeds come from SplitMix64(20240607) pairs (no system random). Even game indices play
/// SPEC_V2, odd ones DEFAULT. Count: env MVE_PROP_GAMES (default 10000, the same default as the Python suite).
final class PropertyTests: XCTestCase {
    static let stepCap = 1500
    static let nGames: Int = Int(ProcessInfo.processInfo.environment["MVE_PROP_GAMES"] ?? "") ?? 10000

    static func pairs(_ n: Int) -> [(UInt64, UInt64)] {
        var meta = SplitMix64(state: 20240607)
        var out: [(UInt64, UInt64)] = []
        for _ in 0..<n {
            let g = meta.next()
            let p = meta.next()
            out.append((g, p))
        }
        return out
    }

    struct Result: Sendable {
        var viol = Violations()
        var stats = GameStats()
        var finalHash = ""
    }

    static func playChecked(idx: Int, gameSeed: UInt64, pseed: UInt64) -> Result {
        var res = Result()
        var v = Violations()
        v.tag = "game \(idx) seed \(gameSeed)"
        let cfg: Config = idx % 2 == 0 ? .specV2 : .default
        var s = newGame(seed: gameSeed, config: cfg)
        var h = stateHash(s)
        var player = RandomPlayer(seed: pseed)
        var snapRng = SplitMix64(state: gameSeed ^ pseed)
        let snapAt = Int(snapRng.bounded(120))
        var snapHash: String? = nil
        var actions: [[JSONScalar]] = []
        var perQ: [Int: Int] = [:]
        var steps = 0
        while s.phase != .runOver {
            if steps >= stepCap { v.bad("P6", "step cap reached (no termination)"); break }
            if steps == snapAt { snapHash = h }
            let a = player.choose(s)
            actions.append(a)
            steps += 1
            let (ns, evs) = reduce(s, raw: a)
            let nh = stateHash(ns)
            Invariants.checkStep(prev: s, prevHash: h, raw: a, next: ns, nextHash: nh, events: evs,
                                 perQ: &perQ, stats: &res.stats, v: &v)
            s = ns
            h = nh
        }
        Invariants.checkEnd(s, gameSeed: gameSeed, perQ: perQ, stats: &res.stats, v: &v)
        res.stats.steps = steps
        // P7: replay the action list in two parts, checking the mid-game snapshot and the end.
        let k = min(snapAt, actions.count)
        var r = newGame(seed: gameSeed, config: cfg)
        for a in actions[..<k] { r = reduce(r, raw: a).0 }
        if let sh = snapHash, stateHash(r) != sh { v.bad("P7", "mid-game snapshot hash differs on replay (k=\(k))") }
        for a in actions[k...] { r = reduce(r, raw: a).0 }
        if stateHash(r) != h { v.bad("P7", "replayed final hash differs") }
        if idx % 8 == 0 {
            let r2 = replay(seed: gameSeed, rawActions: actions, config: cfg).0
            if stateHash(r2) != h { v.bad("P7", "replay() hash differs") }
        }
        res.viol = v
        res.finalHash = h
        return res
    }

    /// Played once per process, shared by the tests (concurrently over games).
    nonisolated(unsafe) static var cache: (Violations, GameStats, Double)? = nil
    static let lock = NSLock()

    static func results() -> (Violations, GameStats, Double) {
        lock.lock()
        defer { lock.unlock() }
        if let c = cache { return c }
        let t0 = Date()
        let prs = pairs(nGames)
        let box = GoldenParityTests.Box([Result](repeating: Result(), count: prs.count))
        DispatchQueue.concurrentPerform(iterations: prs.count) { i in
            box.set(i, playChecked(idx: i, gameSeed: prs[i].0, pseed: prs[i].1))
        }
        var viol = Violations()
        var stats = GameStats()
        for r in box.items { viol.merge(r.viol); stats.add(r.stats) }
        let dt = Date().timeIntervalSince(t0)
        print("Properties: \(prs.count) games, \(stats.steps) steps, rejected \(stats.rejected), won \(stats.won), "
              + "indicted \(stats.indicted), bankrupt \(stats.bankrupt), divest \(stats.divest), "
              + "margin sales \(stats.sales), seat3 games \(stats.seats3), max loop \(stats.maxLoop), "
              + "max actions/quarter \(stats.maxQActions), \(dt) s")
        cache = (viol, stats, dt)
        return cache!
    }

    private func check(_ prop: String) {
        let (v, _, _) = Self.results()
        let msgs = v.byProp[prop] ?? []
        XCTAssertTrue(msgs.isEmpty, "\(prop): \(msgs.count) violations, first: \(Array(msgs.prefix(5)))")
    }

    func testP1_sharesSumAndFloor() { check("P1") }
    func testP2_heatAndIndictment() { check("P2") }
    func testP3_influenceLoyaltyCaps() { check("P3") }
    func testP4_debtCashAfterSettlement() { check("P4") }
    func testP5_seatPrefixAndControl() { check("P5") }
    func testP7_determinismAndReplay() { check("P7") }

    /// P6 is reported by the same games (termination, loop bound, per-quarter action bound, score, RNG accounting).
    func testP6_terminationAndBounds() {
        check("P6")
        let (_, st, _) = Self.results()
        XCTAssertLessThanOrEqual(st.maxLoop, 25)
        XCTAssertLessThanOrEqual(st.maxQActions, 21)
    }

    /// The random player reaches the interesting branches (sanity, as test_random_play_coverage).
    func testP_randomPlayReachesInterestingBranches() throws {
        try XCTSkipIf(Self.nGames < 300, "coverage needs >= 300 games")
        let (_, t, _) = Self.results()
        XCTAssertGreaterThan(t.rejected, 0)
        XCTAssertGreaterThan(t.won, 0)
        XCTAssertGreaterThan(t.indicted, 0)
        XCTAssertGreaterThan(t.divest, 0)
        XCTAssertGreaterThan(t.sales, 0)
    }

    /// Card 3 option A gives +12 Influence; Influence must stay <= 100 (P3).
    func testP3_card3OptionARespectsInfluenceCap() {
        var s = newGame(seed: 1, config: .specV2, deck: [3, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12])
        s.influence = 95
        let (ns, evs) = reduce(s, .chooseEvent("A"))
        XCTAssertFalse(evs.contains { if case .rejected = $0 { return true } else { return false } })
        XCTAssertTrue(ns.influence >= 0 && ns.influence <= 100, "influence \(ns.influence)")
    }

    /// The reference game generator never sees system randomness: same seeds, same hash twice (P7).
    func testP7_sameSeedsSameFinalHashTwice() {
        let a = Self.playChecked(idx: 0, gameSeed: 12345, pseed: 678)
        let b = Self.playChecked(idx: 0, gameSeed: 12345, pseed: 678)
        XCTAssertEqual(a.stats.steps, b.stats.steps)
        XCTAssertEqual(a.finalHash, b.finalHash)
        XCTAssertEqual(a.finalHash.count, 64)
        XCTAssertEqual(a.viol.total, 0)
    }
}
