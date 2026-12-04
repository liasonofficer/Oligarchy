import XCTest
import Foundation
@testable import MVEEngine

final class SettlementTests: XCTestCase {

    private let v2 = Config.specV2
    private let v21 = Config.default

    // MARK: helpers

    private func u8State() -> GameState {
        var s = newGame(seed: 1, config: v2, deck: [8, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12])
        s.firms[0].stance = stancePredatory
        s.firms[1].seats = 1
        s.debt = 5000
        s.cash = 4800
        s.influence = 19
        s.heat = 5
        return s
    }

    private func marginFixture(debt: Int, cfg: Config? = nil) -> GameState {
        var s = newGame(seed: 1, config: cfg ?? v2)
        s.firms[0].v = 48000
        s.firms[0].vc = 48000
        s.firms[1].v = 36000
        s.firms[1].vc = 36000
        s.firms[1].seats = 1
        s.cash = 0
        s.debt = debt
        return s
    }

    private func shares(_ s: GameState) -> [Int] { s.firms.map { $0.share } }

    // MARK: U4 D_max

    func testU4_dMax_specV2() {
        let s = newGame(seed: 1, config: v2)
        XCTAssertEqual(collateral(s), 32000)
        XCTAssertEqual(dMax(s), 16000)
        // C1 equity as used by the position score: tdiv(v * seats, 3) = 32000 (v, not vc, in heat.py equity)
        XCTAssertEqual(tdiv(s.firms[0].v * s.firms[0].seats, 3), 32000)
    }

    func testU4_dMax_default() {
        let s = newGame(seed: 1, config: v21)
        XCTAssertEqual(collateral(s), 32000)
        XCTAssertEqual(dMax(s), 19142)  // bp(32000, 5982)
    }

    func testSettle_dMax_ltvOverrideAndCollateralUsesVc() {
        var s = newGame(seed: 1, config: v2)
        s.firms[1].seats = 2
        s.ltvBp = 3500
        XCTAssertEqual(dMax(s), 19600)  // bp(32000 + 24000, 3500)
        s.firms[0].vc = 0  // vc, not v, is the collateral base
        XCTAssertEqual(collateral(s), 24000)
    }

    // MARK: U8 settlement worked example

    func testU8_settlementWorkedExample() {
        let s0 = u8State()
        let mid = modifiers(s0)
        XCTAssertEqual(mid.firms.map { $0.margin }, [1200, 1100, 1600, 1800])
        let (_, raw) = updateShares(mid)
        XCTAssertEqual(raw, [2523, 1869, 2803, 2803])
        let before = stateHash(s0)
        let (s, events) = settle(s0)
        XCTAssertEqual(stateHash(s0), before)
        XCTAssertEqual(shares(s), [2393, 1901, 2854, 2852])
        XCTAssertEqual(s.firms.map { $0.pi }, [2928, 2132, 4657, 5236])
        XCTAssertEqual(s.firms.map { $0.piBar }, [3356, 2479, 5194, 5781])
        XCTAssertEqual(s.firms.map { $0.v }, [40272, 29748, 62328, 69372])
        XCTAssertEqual(s.firms.map { $0.piPrev }, [2928, 2132, 4657, 5236])
        XCTAssertEqual(s.cash, 6729)
        XCTAssertEqual(s.debt, 5000)
        XCTAssertEqual(dMax(s), 18382)
        XCTAssertEqual(s.rT, 102000)
        XCTAssertEqual(s.bankrupt, 0)
        XCTAssertEqual(events.first, .sharesUpdated([2393, 1901, 2854, 2852]))
    }

    // MARK: U13 / U14 margin call

    func testU13_marginCallSurvives() {
        let s0 = marginFixture(debt: 30000)
        XCTAssertEqual(dMax(s0), 22000)
        let (s, events, iters) = marginCallLoop(s0)
        let sales = events.filter { if case .marginCallSold = $0 { return true } else { return false } }
        XCTAssertEqual(sales, [.marginCallSold(firm: 1, seatNo: 1, proceeds: 8400),
                               .marginCallSold(firm: 0, seatNo: 2, proceeds: 11200),
                               .marginCallSold(firm: 0, seatNo: 1, proceeds: 11200)])
        XCTAssertTrue(s.firms.allSatisfy { $0.seats == 0 })
        XCTAssertEqual(s.debt, 0)
        XCTAssertEqual(s.cash, 800)
        XCTAssertEqual(s.bankrupt, 0)
        XCTAssertLessThanOrEqual(iters, 25)
        XCTAssertEqual(s0.debt, 30000)
        XCTAssertEqual(s0.firms[1].seats, 1)
    }

    func testU14_marginCallBankrupt() {
        let (s, events, iters) = marginCallLoop(marginFixture(debt: 40000))
        XCTAssertTrue(s.firms.allSatisfy { $0.seats == 0 })
        XCTAssertEqual(s.debt, 9200)
        XCTAssertEqual(s.cash, 0)
        XCTAssertEqual(s.bankrupt, 1)
        XCTAssertEqual(events.last, .bankruptcy)
        XCTAssertLessThanOrEqual(iters, 25)
    }

    func testSettle_marginCallBoundaries() {
        // debt == D_max and cash >= 0: no action
        let (a, ea, ia) = marginCallLoop(marginFixture(debt: 22000))
        XCTAssertEqual(ea, [])
        XCTAssertEqual(ia, 0)
        XCTAssertEqual(a.firms[1].seats, 1)
        // one over: a sale of the minority seat (8400) then the sweep clears the debt
        let (b, eb, ib) = marginCallLoop(marginFixture(debt: 22001))
        XCTAssertEqual(eb.first, .marginCallSold(firm: 1, seatNo: 1, proceeds: 8400))
        XCTAssertEqual(ib, eb.count)
        XCTAssertLessThanOrEqual(b.debt, dMax(b))
        // negative cash, no debt, no seats: bankrupt only if cash < 0
        var z = newGame(seed: 1, config: v2)
        z.firms[0].seats = 0
        z.cash = -1
        XCTAssertEqual(marginCallLoop(z).0.bankrupt, 1)
        z.cash = 0
        XCTAssertEqual(marginCallLoop(z).0.bankrupt, 0)
    }

    func testSettle_forcedSaleTieGoesToLowestIndex() {
        var s = newGame(seed: 1, config: v2)
        s.firms[0].seats = 1
        s.firms[1].seats = 1
        s.firms[0].v = 9000
        s.firms[1].v = 9000
        s.cash = 0
        s.debt = 50000
        let (_, ev, _) = marginCallLoop(s)
        XCTAssertEqual(ev.first, .marginCallSold(firm: 0, seatNo: 1, proceeds: 2100))
    }

    // MARK: spillover, shares, margins

    func testSettle_spilloverCap() {
        var s = newGame(seed: 1, config: v2)
        s.firms[0].seats = 0
        for i in 0..<3 { s.firms[i].stance = stancePredatory }
        XCTAssertEqual(spillover(s), [-800, -800, -800, -1200])
        s.cfg.spillPredatoryBp = -500
        XCTAssertEqual(spillover(s)[3], -1200)
    }

    func testSettle_spilloverSameControllerAndMinority() {
        var s = newGame(seed: 1, config: v2)
        s.firms[1].seats = 2
        s.firms[2].seats = 1
        s.firms[0].stance = stancePredatory
        XCTAssertEqual(spillover(s), [0, 0, -400, -400])
    }

    func testSettle_residualTieGoesToLowestIndex() {
        let (s, _) = settle(u8State())
        XCTAssertEqual(s.firms[2].share, 2854)
        XCTAssertEqual(s.firms[3].share, 2852)
        // pure tie: four equal raw shares, residual (if any) goes to firm 0
        var t = newGame(seed: 1, config: v2)
        for i in 0..<4 { t.firms[i].share = 2500 }
        t.cfg.baseShare = [2500, 2500, 2500, 2500]
        let (n, _) = updateShares(t)
        XCTAssertEqual(shares(n), [2500, 2500, 2500, 2500])
    }

    func testSettle_marginClamp() {
        var s = newGame(seed: 1, config: v2)
        s.firms[1].eventMod = -5000
        s.firms[1].eventModTimer = 1
        s.firms[2].eventMod = 9000
        s.firms[2].eventModTimer = 1
        var m = modifiers(s)
        XCTAssertEqual(m.firms[1].margin, -3000)
        XCTAssertEqual(m.firms[2].margin, 6500)
        s.firms[2].eventModTimer = 0
        m = modifiers(s)
        XCTAssertEqual(m.firms[2].margin, 2000)
    }

    func testSettle_senateSynergyAuditSpecV2() {
        var s = newGame(seed: 1, config: v2)
        s.firms[1].seats = 2
        s.offices[2].held = 1
        s.firms[1].auditTimer = 1
        let m = modifiers(s)
        XCTAssertEqual(m.firms[0].margin, 2000 + 500 + 200)
        XCTAssertEqual(m.firms[1].margin, 1500 + 500 + 200 - 1000)
    }

    func testSettle_conglomerateRuleV22() {
        // v2.2 default: synergy 100*(n-1) + conglomerate 400*max(0, n-2)
        var s = newGame(seed: 1, config: v21)
        s.firms[1].seats = 2
        XCTAssertEqual(modifiers(s).firms[0].margin, 2000 + 100)  // n = 2: no conglomerate bonus
        s.firms[2].seats = 2
        XCTAssertEqual(modifiers(s).firms[0].margin, 2000 + 200 + 400)  // n = 3
        XCTAssertEqual(modifiers(s).firms[2].margin, 2000 + 200 + 400)
        s.firms[3].seats = 3
        XCTAssertEqual(modifiers(s).firms[0].margin, 2000 + 300 + 800)  // n = 4
        // SPEC_V2 has conglomerateBp 0 and synergy 200
        var t = newGame(seed: 1, config: v2)
        t.firms[1].seats = 2
        t.firms[2].seats = 2
        XCTAssertEqual(modifiers(t).firms[0].margin, 2000 + 400)
    }

    func testSettle_retainersAndInterest() {
        var s = newGame(seed: 1, config: v2)
        s.offices[0].held = 1
        s.offices[1].held = 1
        s.offices[0].retainerOn = 1
        s.offices[1].retainerOn = 1
        s.cash = 2000
        let s2 = payRetainers(s)
        XCTAssertEqual(s2.cash, 500)
        XCTAssertEqual(s2.offices[0].paid, 1)
        XCTAssertEqual(s2.offices[1].paid, 0)
        s.debt = 1000
        s.heat = 50
        XCTAssertEqual(interest(s).cash, 2000 - 60)
        s.heat = 49
        XCTAssertEqual(interest(s).cash, 2000 - 40)
    }

    func testSettle_doesNotMutateInputAndSCtrlAfterLoop() {
        var s0 = newGame(seed: 1, config: v2)
        let h = stateHash(s0)
        _ = settle(s0)
        XCTAssertEqual(stateHash(s0), h)
        for i in 1...2 { s0.firms[i].seats = 2 }
        s0.cash = 0
        s0.debt = 80000
        let (s, _) = settle(s0)
        XCTAssertEqual(s.firms.map { $0.seats }, [0, 0, 1, 0])
        XCTAssertEqual(s.sCtrlLast, 0)
    }

    // MARK: Python parity vectors (settlement_vectors.json; stage-by-stage, pinned + seeded random states)

    private func int(_ v: Any) -> Int { (v as! NSNumber).intValue }

    private func applySpec(_ spec: [String: Any], _ preset: String) -> GameState {
        var s = newGame(seed: 1, config: preset == "SPEC_V2" ? v2 : v21)
        for (k, v) in (spec["top"] as? [String: Any]) ?? [:] {
            let n = int(v)
            switch k {
            case "cash": s.cash = n
            case "debt": s.debt = n
            case "heat": s.heat = n
            case "influence": s.influence = n
            case "r_t": s.rT = n
            case "growth_bp": s.growthBp = n
            case "ltv_bp": s.ltvBp = n
            default: XCTFail("unknown top key \(k)")
            }
        }
        for (i, d) in ((spec["firms"] as? [[String: Any]]) ?? []).enumerated() {
            for (k, v) in d {
                let n = int(v)
                switch k {
                case "share": s.firms[i].share = n
                case "seats": s.firms[i].seats = n
                case "stance": s.firms[i].stance = n
                case "v": s.firms[i].v = n
                case "vc": s.firms[i].vc = n
                case "pi_prev": s.firms[i].piPrev = n
                case "audit_timer": s.firms[i].auditTimer = n
                case "boost": s.firms[i].boost = n
                case "boost_timer": s.firms[i].boostTimer = n
                case "event_mod": s.firms[i].eventMod = n
                case "event_mod_timer": s.firms[i].eventModTimer = n
                default: XCTFail("unknown firm key \(k)")
                }
            }
        }
        for (i, d) in ((spec["offices"] as? [[String: Any]]) ?? []).enumerated() {
            for (k, v) in d {
                let n = int(v)
                switch k {
                case "held": s.offices[i].held = n
                case "retainer_on": s.offices[i].retainerOn = n
                default: XCTFail("unknown office key \(k)")
                }
            }
        }
        for (k, v) in (spec["cfg"] as? [String: Any]) ?? [:] {
            switch k {
            case "spill_predatory_bp": s.cfg.spillPredatoryBp = int(v)
            default: XCTFail("unknown cfg key \(k)")
            }
        }
        return s
    }

    private func evStrings(_ events: [SettleEvent]) -> [String] {
        events.map { e in
            switch e {
            case .sharesUpdated(let a): return "sharesUpdated:" + a.map { String($0) }.joined(separator: ",")
            case .marginCallSweep(let p): return "sweep:\(p)"
            case .marginCallSold(let f, let n, let p): return "sold:\(f),\(n),\(p)"
            case .bankruptcy: return "bankruptcy"
            }
        }
    }

    func testSettle_pythonParityVectors() throws {
        let root = try TestPaths.jsonFixture("settlement_vectors.json") as! [String: [[String: Any]]]
        var rows = 0
        var loopSales = 0
        var bankrupts = 0
        var absentKeys = 0
        let optionalKeys = ["spillover", "modifiers", "update_shares", "valuations", "cashflow", "interest",
                            "pay_retainers", "collateral", "d_max", "margin_call_loop", "settle"]
        for preset in ["SPEC_V2", "DEFAULT"] {
            for (n, row) in root[preset]!.enumerated() {
                let tag = "\(preset)#\(n)"
                absentKeys += optionalKeys.filter { row[$0] == nil }.count
                let s = applySpec(row["spec"] as! [String: Any], preset)
                rows += 1
                if let e = row["spillover"] as? [NSNumber] { XCTAssertEqual(spillover(s), e.map { $0.intValue }, tag) }
                if let e = row["modifiers"] as? String { XCTAssertEqual(stateHash(modifiers(s)), e, "modifiers \(tag)") }
                if let e = row["update_shares"] as? [String: Any] {
                    let (ns, raw) = updateShares(modifiers(s))
                    XCTAssertEqual(stateHash(ns), e["state"] as! String, "shares \(tag)")
                    XCTAssertEqual(raw, (e["raw"] as! [NSNumber]).map { $0.intValue }, "raw \(tag)")
                }
                if let e = row["valuations"] as? String { XCTAssertEqual(stateHash(valuations(modifiers(s))), e, "valuations \(tag)") }
                if let e = row["cashflow"] as? String { XCTAssertEqual(stateHash(cashflow(s)), e, "cashflow \(tag)") }
                if let e = row["interest"] as? String { XCTAssertEqual(stateHash(interest(s)), e, "interest \(tag)") }
                if let e = row["pay_retainers"] as? String { XCTAssertEqual(stateHash(payRetainers(s)), e, "retainers \(tag)") }
                if let e = row["collateral"] as? NSNumber { XCTAssertEqual(collateral(s), e.intValue, "collateral \(tag)") }
                if let e = row["d_max"] as? NSNumber { XCTAssertEqual(dMax(s), e.intValue, "dMax \(tag)") }
                if let e = row["margin_call_loop"] as? [String: Any] {
                    let (ns, ev, it) = marginCallLoop(s)
                    XCTAssertEqual(stateHash(ns), e["state"] as! String, "loop \(tag)")
                    XCTAssertEqual(evStrings(ev), e["events"] as! [String], "loop events \(tag)")
                    XCTAssertEqual(it, int(e["iters"]!), "iters \(tag)")
                    loopSales += ev.count
                    if ns.bankrupt == 1 { bankrupts += 1 }
                }
                if let e = row["settle"] as? [String: Any] {
                    let (ns, ev) = settle(s)
                    XCTAssertEqual(canonicalJSON(ns), e["canonical"] as! String, "settle canonical \(tag)")
                    XCTAssertEqual(stateHash(ns), e["state"] as! String, "settle \(tag)")
                    XCTAssertEqual(evStrings(ev), e["events"] as! [String], "settle events \(tag)")
                }
            }
        }
        // Vacuous-skip guard: every row carries every checked block today (absent block == silently skipped check).
        XCTAssertEqual(absentKeys, 0, "settlement vector blocks missing (checks skipped)")
        XCTAssertGreaterThan(rows, 400)
        XCTAssertGreaterThan(loopSales, 100, "vectors must exercise the margin loop")
        XCTAssertGreaterThan(bankrupts, 5, "vectors must exercise bankruptcy")
    }
}
