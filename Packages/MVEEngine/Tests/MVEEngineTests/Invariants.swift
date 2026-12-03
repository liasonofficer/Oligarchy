import Foundation
@testable import MVEEngine

/// Invariants P1-P7 (spec 9.2) applied after every action of a random-play game, as in
/// tools/mve_ref/tests/test_properties.py `play_checked`, plus the S9 additions (shares sum after every step,
/// independent score formula, RNG accounting).
struct Violations {
    private(set) var byProp: [String: [String]] = [:]
    var tag = ""
    mutating func bad(_ prop: String, _ msg: String) { byProp[prop, default: []].append("\(tag): \(msg)") }
    mutating func merge(_ o: Violations) { for (k, v) in o.byProp { byProp[k, default: []].append(contentsOf: v) } }
    var total: Int { byProp.values.reduce(0) { $0 + $1.count } }
}

struct GameStats {
    var rejected = 0, divest = 0, sales = 0, indicted = 0, bankrupt = 0, won = 0
    var maxLoop = 0, maxQActions = 0, steps = 0, seats3 = 0
    mutating func add(_ o: GameStats) {
        rejected += o.rejected; divest += o.divest; sales += o.sales; indicted += o.indicted
        bankrupt += o.bankrupt; won += o.won; seats3 += o.seats3; steps += o.steps
        maxLoop = max(maxLoop, o.maxLoop); maxQActions = max(maxQActions, o.maxQActions)
    }
}

enum Invariants {
    static func verb(_ raw: [JSONScalar]) -> String {
        if case .string(let v) = raw[0] { return v }
        return ""
    }

    static func intArg(_ raw: [JSONScalar], _ i: Int) -> Int? {
        if raw.count > i, case .int(let v) = raw[i] { return v }
        return nil
    }

    /// Spec 6.11 recomputed here, independent of Heat.swift.
    static func independentScore(_ s: GameState) -> Int {
        var eq = 0
        for f in s.firms { eq += tdiv(f.v * f.seats, 3) }
        var ten = 0
        for o in s.offices { ten += o.tenure }
        return s.cash + eq - s.debt + s.cfg.tenureScore * ten - s.cfg.heatScoreWeight * s.heat
    }

    /// Checks one attempted action. `perQ` counts accepted actions per quarter (caller owned).
    static func checkStep(prev s: GameState, prevHash: String, raw: [JSONScalar], next ns: GameState,
                          nextHash: String, events evs: [Event], perQ: inout [Int: Int],
                          stats: inout GameStats, v: inout Violations) {
        let rejected = evs.contains { if case .rejected = $0 { return true } else { return false } }
        if rejected {
            stats.rejected += 1
            if nextHash != prevHash { v.bad("P7", "rejected action \(raw) changed the state") }
            if ns.phase != s.phase { v.bad("P7", "rejected action \(raw) changed the phase") }
        } else {
            let qcur = max(s.q, 1)
            perQ[qcur, default: 0] += 1
            let name = verb(raw)
            // P5: seats move by at most +1, only through buySeat; they only fall in advance/endActions.
            for i in 0..<nFirms {
                let d = ns.firms[i].seats - s.firms[i].seats
                if name == "buySeat" && i == intArg(raw, 1) {
                    if d != 1 { v.bad("P5", "buySeat \(i) changed seats by \(d)") }
                } else if name == "advance" || name == "endActions" {
                    if d > 0 { v.bad("P5", "seats rose during auto phases (firm \(i))") }
                } else if d != 0 {
                    v.bad("P5", "action \(raw) changed seats of firm \(i)")
                }
            }
            if name == "setStance", let f = intArg(raw, 1), s.firms[f].seats < 2 {
                v.bad("P5", "stance set on an uncontrolled firm")
            }
            if name == "advance" || name == "endActions" {
                var sharesEv = 0
                for e in evs {
                    if case .settle(.sharesUpdated(let sh)) = e {
                        sharesEv += 1
                        if sh.reduce(0, +) != 10000 || (sh.min() ?? 0) < 1 { v.bad("P1", "shares \(sh)") }
                    }
                }
                if sharesEv == 0 { v.bad("P1", "no sharesUpdated event after advance") }
                // P6: margin loop iterations (settlement loop and post-divestiture loop separately)
                let cut = evs.firstIndex { if case .heatUpdated = $0 { return true } else { return false } } ?? evs.count
                for part in [Array(evs[..<cut]), Array(evs[cut...])] {
                    var n = 0
                    for e in part {
                        switch e {
                        case .settle(.marginCallSweep), .settle(.marginCallSold): n += 1
                        default: break
                        }
                    }
                    stats.maxLoop = max(stats.maxLoop, n)
                    if n > 25 { v.bad("P6", "margin loop \(n) iterations") }
                }
                for e in evs {
                    if case .divestiture = e { stats.divest += 1 }
                    if case .settle(.marginCallSold) = e { stats.sales += 1 }
                }
                if ns.bankrupt == 0 {
                    if ns.debt > dMax(ns) { v.bad("P4", "debt \(ns.debt) > D_max \(dMax(ns))") }
                    if ns.cash < 0 { v.bad("P4", "cash \(ns.cash) < 0") }
                }
                if ns.phase != .runOver && ns.heat >= 100 { v.bad("P2", "game continued with heat \(ns.heat)") }
                if ns.phase != .runOver && ns.q != qcur + 1 {
                    v.bad("P6", "quarter did not advance by one (\(s.q) -> \(ns.q))")
                }
            }
            if ns.bankrupt == 0 && ns.cash < 0 { v.bad("P4", "cash \(ns.cash) < 0 after \(raw)") }
            if ns.debt < 0 { v.bad("P4", "debt \(ns.debt) < 0 after \(raw)") }
        }
        // After every step, accepted or not.
        if ns.heat < 0 { v.bad("P2", "heat \(ns.heat) < 0") }
        if ns.influence < 0 || ns.influence > 100 { v.bad("P3", "influence \(ns.influence) after \(raw)") }
        for (o, off) in ns.offices.enumerated() where off.loyalty < 0 || off.loyalty > 100 {
            v.bad("P3", "loyalty \(off.loyalty) (office \(o)) after \(raw)")
        }
        if ns.quashUses > 3 || ns.subsidyUses > 2 { v.bad("P3", "quash \(ns.quashUses) subsidy \(ns.subsidyUses)") }
        for (i, f) in ns.firms.enumerated() where f.seats < 0 || f.seats > 3 { v.bad("P5", "firm \(i) seats \(f.seats)") }
        if ns.firms.reduce(0, { $0 + $1.share }) != 10000 { v.bad("P1", "shares sum != 10000 after \(raw)") }
    }

    /// End-of-game checks (termination, score formulas, RNG accounting, nothing accepted after runOver).
    static func checkEnd(_ s: GameState, gameSeed: UInt64, perQ: [Int: Int], stats: inout GameStats,
                         v: inout Violations) {
        if s.phase != .runOver { v.bad("P6", "game did not reach runOver") }
        if s.q > s.cfg.quarters { v.bad("P6", "q = \(s.q) > \(s.cfg.quarters)") }
        if s.bankrupt != 0 { stats.bankrupt += 1 }
        if s.indicted != 0 { stats.indicted += 1 }
        let S = independentScore(s)
        if S != positionScore(s) { v.bad("P6", "positionScore \(positionScore(s)) != independent \(S)") }
        if s.phase == .runOver && s.bankrupt == 0 && s.indicted == 0 {
            stats.won += 1
            if s.q != s.cfg.quarters { v.bad("P6", "surviving run ended at q = \(s.q)") }
            if s.score != S { v.bad("P6", "score \(s.score) != S \(S)") }
        }
        if (s.bankrupt != 0 || s.indicted != 0) && s.score != min(0, S) {
            v.bad("P6", "lost run with score \(s.score), expected min(0, S) = \(min(0, S))")
        }
        if s.indicted != 0 && s.heat < 100 { v.bad("P2", "indicted with heat \(s.heat)") }
        if s.phase == .runOver {
            let h = stateHash(s)
            for extra in [[JSONScalar.string("advance")], [.string("chooseEvent"), .string("A")],
                          [.string("borrow"), .int(1)]] {
                let (n2, ev2) = reduce(s, raw: extra)
                if !ev2.contains(where: { if case .rejected = $0 { return true } else { return false } })
                    || stateHash(n2) != h {
                    v.bad("P2", "action \(extra) accepted after runOver")
                }
            }
        }
        let mq = perQ.values.max() ?? 0
        stats.maxQActions = mq
        if mq > 1 + 16 + 2 + 2 { v.bad("P6", "\(mq) accepted actions in one quarter") }
        if s.firms.contains(where: { $0.seats == 3 }) { stats.seats3 += 1 }
        // RNG accounting (A3): 11 shuffle draws plus one draw per DOJ roll, nothing else.
        var ref = SplitMix64(state: gameSeed)
        _ = shuffle12(&ref)
        for _ in 0..<s.dojRolls { _ = ref.bounded(10000) }
        if ref.state != s.rngState { v.bad("P6", "rngState is not 11 + dojRolls draws (dojRolls \(s.dojRolls))") }
        if s.dojRolls > 12 { v.bad("P6", "dojRolls \(s.dojRolls) > 12") }
    }
}
