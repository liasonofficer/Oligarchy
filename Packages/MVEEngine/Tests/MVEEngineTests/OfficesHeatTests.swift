import XCTest
import Foundation
@testable import MVEEngine

/// S6: offices, Heat/DOJ, lost-run scoring. Hand-pinned cases mirror tools/mve_ref/tests/test_heat.py and
/// test_offices.py; parity tests replay offices_vectors.json and heat_vectors.json.
final class OfficesHeatTests: XCTestCase {

    private let v2 = Config.specV2
    private let v21 = Config.default

    private func heatBase(_ heat: Int = 5, _ cfg: Config = .specV2) -> GameState {
        var s = newGame(seed: 1, config: cfg)
        s.phase = .heatDoj
        s.q = 1
        s.heat = heat
        return s
    }

    private func actionsState(_ cfg: Config = .specV2) -> GameState {
        var s = newGame(seed: 1, config: cfg)
        s.q = 1
        s.phase = .actions
        return s
    }

    private func hold(_ s: inout GameState, _ o: Int, loyalty: Int = 100, retainer: Bool = true) {
        s.offices[o].held = 1
        s.offices[o].loyalty = loyalty
        s.offices[o].retainerOn = retainer ? 1 : 0
    }

    /// Next quarter's start for the power/PR bookkeeping: q += 1 and used_this_q cleared (as the Heat phase does).
    private func nextQuarter(_ s: GameState) -> GameState {
        var n = decrementTimers(s)
        n.q += 1
        return n
    }

    private func names(_ ev: [Event]) -> [String] { ev.map { String($0.tag.split(separator: ":")[0]) } }

    private func ok<T>(_ r: @autoclosure () throws(RejectReason) -> T, file: StaticString = #filePath, line: UInt = #line) -> T? {
        do { return try r() } catch {
            XCTFail("unexpected rejection \(error)", file: file, line: line)
            return nil
        }
    }

    private func rejection<T>(_ r: @autoclosure () throws(RejectReason) -> T) -> RejectReason? {
        do { _ = try r(); return nil } catch { return error }
    }

    // MARK: Heat update (6.8) and cooling

    func testHeat_updateFormula() {
        var s = heatBase(30)
        s.firms[0].share = 4000
        s.firms[1].share = 3000  // S_ctrl 4000 (C1 controlled): excess 0
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 27)  // -3 cooling
        s.firms[0].share = 6000
        s.firms[1].share = 1000
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 30 + 10 - 3)  // U2: excess 10 at 6000
        s.firms[0].stance = stancePredatory
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 30 + 10 + 3 - 3)
        s.firms[0].stance = stanceGouge
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 30 + 10 + 6 - 3)
    }

    func testHeat_coolingRegulatorAndFloor() {
        var s = heatBase(10)
        hold(&s, 0)
        s.offices[0].paid = 1
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 5)  // cooling 3 + 2
        XCTAssertEqual(heatPhase(heatBase(1), r: 9999).0.heat, 0)
    }

    func testHeat_coolingBaseDiffersByPreset() {
        XCTAssertEqual(heatPhase(heatBase(30, v2), r: 9999).0.heat, 27)
        XCTAssertEqual(heatPhase(heatBase(30, v21), r: 9999).0.heat, 26)
    }

    func testHeat_monopolySlopeDiffersByPreset() {
        for (cfg, slope) in [(v2, 50), (v21, 77)] {
            var s = heatBase(30, cfg)
            s.firms[0].share = 6000
            s.firms[1].share = 1000
            let excess = tdiv(2000 * slope, 10000)
            XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 30 + excess - cfg.coolingBase)
        }
    }

    func testHeat_uncontrolledPredatoryAddsNoStanceHeat() {
        var s = heatBase(20)
        s.firms[1].stance = stancePredatory
        XCTAssertEqual(heatPhase(s, r: 9999).0.heat, 17)
    }

    // MARK: U10 DOJ boundary

    func testU10_boundaryHitAt3999_specV2() {
        var s = heatBase(83)  // 83 - cooling 3 = 80 -> p = 200 * 20 = 4000
        s.debt = 0
        let (n, ev) = heatPhase(s, r: 3999)
        XCTAssertTrue(ev.contains(.dojRoll(p: 4000, roll: 3999, hit: true)))
        XCTAssertEqual(n.heat, 70)
        XCTAssertEqual(n.firms[0].seats, 1)
        XCTAssertEqual(n.firms[0].divestLock, 4)  // not decremented in the Heat phase that set it (A1)
        XCTAssertEqual(n.firms[0].everDivested, 1)
        XCTAssertEqual(n.cash, 20000 + 8000)      // bp(tdiv(48000, 3), 5000), no debt
        XCTAssertEqual(n.bankrupt, 0)
        XCTAssertEqual(n.dojRolls, 1)
    }

    func testU10_boundaryMissAt4000_specV2() {
        let (n, ev) = heatPhase(heatBase(83), r: 4000)
        XCTAssertTrue(ev.contains(.dojRoll(p: 4000, roll: 4000, hit: false)))
        XCTAssertEqual([n.heat, n.firms[0].seats, n.firms[0].divestLock], [80, 2, 0])
    }

    func testU10_boundary_default() {
        // DEFAULT: cooling 4, slope 300: heat 84 -> 80 -> p = 300 * 20 = 6000
        let s = heatBase(84, v21)
        let (hit, evH) = heatPhase(s, r: 5999)
        XCTAssertTrue(evH.contains(.dojRoll(p: 6000, roll: 5999, hit: true)))
        XCTAssertEqual([hit.heat, hit.firms[0].seats, hit.firms[0].divestLock], [70, 1, 4])
        let (miss, evM) = heatPhase(s, r: 6000)
        XCTAssertTrue(evM.contains(.dojRoll(p: 6000, roll: 6000, hit: false)))
        XCTAssertEqual([miss.heat, miss.firms[0].seats, miss.firms[0].divestLock], [80, 2, 0])
    }

    func testU10_withAttorneyGeneralShift() {
        var s = heatBase(83)
        hold(&s, 1)
        s.offices[1].paid = 1
        let (_, ev) = heatPhase(s, r: 0)
        XCTAssertTrue(ev.contains(.dojRoll(p: 2000, roll: 0, hit: true)))  // 200 * (80 - 60 - 10)
    }

    func testHeat_divestLockCountsDownOnLaterHeatPhases() {
        var s = heatBase(83)
        s = heatPhase(s, r: 3999).0
        for want in [3, 2, 1, 0] {
            s.phase = .heatDoj
            s.heat = 5
            s.q = 1
            s = heatPhase(s, r: 9999).0
            XCTAssertEqual(s.firms[0].divestLock, want)
        }
    }

    func testHeat_divestitureProceedsGoToDebtFirst() {
        var s = heatBase(83)
        s.debt = 5000
        var n = heatPhase(s, r: 0).0
        XCTAssertEqual([n.debt, n.cash], [0, 23000])
        s = heatBase(83)
        s.debt = 10000
        n = heatPhase(s, r: 0).0
        XCTAssertEqual([n.debt, n.cash], [2000, 20000])
    }

    func testHeat_divestitureTargetSelection() {
        var s = heatBase(83)
        s.firms[1].seats = 2
        s.firms[1].v = 50000  // larger V than C1 (48000)
        var n = heatPhase(s, r: 0).0
        XCTAssertEqual([n.firms[1].seats, n.firms[0].seats], [1, 2])
        s = heatBase(83)
        s.firms[2].seats = 3
        s.firms[2].v = 48000  // tie with C1: lowest index
        s.firms[1].seats = 0
        n = heatPhase(s, r: 0).0
        XCTAssertEqual([n.firms[0].seats, n.firms[2].seats], [1, 3])
        s = heatBase(83)
        s.firms[0].seats = 0
        s.firms[1].seats = 1
        s.firms[3].seats = 1
        s.firms[1].v = 30000
        s.firms[3].v = 70000
        n = heatPhase(s, r: 0).0
        XCTAssertEqual([n.firms[3].seats, n.firms[1].seats, n.firms[3].divestLock], [0, 1, 4])
    }

    func testHeat_A6_noSeatsNoEffectButDrawConsumed() {
        var s = heatBase(83)
        s.firms[0].seats = 0
        let before = s.rngState
        let (n, _) = heatPhase(s)
        XCTAssertEqual(n.heat, 80)
        XCTAssertNotEqual(n.rngState, before)
        XCTAssertEqual(n.dojRolls, 1)
        let (m, ev) = heatPhase(s, r: 0)
        XCTAssertEqual(m.heat, 80)
        XCTAssertFalse(names(ev).contains("divestiture"))
    }

    func testHeat_defaultDrawIsStateRngBounded() {
        let s = heatBase(5)
        var ref = SplitMix64(state: s.rngState)
        let expect = Int(ref.bounded(10000))
        let (n, ev) = heatPhase(s)
        let rolls = ev.compactMap { e -> Int? in if case .dojRoll(_, let r, _) = e { return r } else { return nil } }
        XCTAssertEqual(rolls, [expect])
        XCTAssertEqual(n.rngState, ref.state)
    }

    func testHeat_injectedRDoesNotTouchRng() {
        let s = heatBase(5)
        XCTAssertEqual(heatPhase(s, r: 1).0.rngState, s.rngState)
    }

    // MARK: indictment, lost-run scoring

    func testHeat_indictmentBeforeDrawNoDraw() {
        let s = heatBase(103)
        let (n, ev) = heatPhase(s)
        XCTAssertEqual([n.indicted, n.bankrupt], [1, 0])
        XCTAssertEqual(n.phase, .runOver)
        // S = 20000 + 32000 - 1000 * 100 = -48000 < 0: a lost run scores S, not 0
        XCTAssertEqual(n.score, -48000)
        XCTAssertEqual(n.score, min(0, positionScore(n)))
        XCTAssertEqual(n.rngState, s.rngState)
        XCTAssertEqual(n.dojRolls, 0)  // indictment consumes no draw
        XCTAssertFalse(names(ev).contains("dojRoll"))
        XCTAssertEqual(ev.suffix(2), [.runLost("indicted"), .runOver(-48000)])
        let t = heatPhase(heatBase(102), r: 9999).0  // 102 - 3 = 99 < 100: survives
        XCTAssertEqual([t.indicted, t.dojRolls], [0, 1])
        XCTAssertEqual(t.phase, .event)
    }

    func testHeat_indictmentThresholdDefaultPreset() {
        // DEFAULT cooling 4: heat 103 -> 99 survives, 104 -> 100 indicted
        XCTAssertEqual(heatPhase(heatBase(103, v21), r: 9999).0.indicted, 0)
        XCTAssertEqual(heatPhase(heatBase(104, v21), r: 9999).0.indicted, 1)
    }

    func testHeat_lostRunPositiveSScoresZero() {
        var s = heatBase(5)
        s.bankrupt = 1
        XCTAssertGreaterThan(positionScore(s), 0)
        XCTAssertEqual(finalScore(s), 0)
        XCTAssertEqual(lostRunScore(s), 0)
        s = heatBase(5)
        s.indicted = 1
        XCTAssertEqual(finalScore(s), 0)
        XCTAssertEqual(lostRunScore(s), 0)
    }

    func testHeat_indictmentNegativeSScoresSExactly() {
        var s = heatBase(103)
        s.debt = 200000
        s.offices[0].tenure = 1
        let (n, ev) = heatPhase(s)
        XCTAssertEqual([n.indicted, n.heat], [1, 100])
        let expected = 20000 + 32000 - 200000 + 2000 - 100000
        XCTAssertEqual(expected, -246000)
        XCTAssertEqual(n.score, expected)
        XCTAssertEqual(ev.last, .runOver(expected))
        XCTAssertTrue(ev.contains(.runLost("indicted")))
        var alive = n
        alive.indicted = 0
        XCTAssertEqual(finalScore(alive), expected)
    }

    func testHeat_lostRunScoreBankruptHandComputed() {
        var s = heatBase(5)
        for i in 0..<s.firms.count { s.firms[i].seats = 0 }
        s.bankrupt = 1
        s.cash = 1000
        s.debt = 9000
        s.heat = 4
        s.offices[0].tenure = 1
        // 1000 + 0 - 9000 + 2000 - 4000 = -10000
        XCTAssertEqual(finalScore(s), -10000)
        XCTAssertEqual(lostRunScore(s), -10000)
    }

    func testHeat_scoreCountsDebtAndTenure() {
        var s = heatBase(5)
        s.debt = 4000
        s.offices[0].tenure = 2
        s.offices[1].tenure = 1
        XCTAssertEqual(finalScore(s), 20000 + 32000 - 4000 + 6000 - 5000)
    }

    func testHeat_scoreWeightsByPreset() {
        // heatScoreWeight 1000 (SPEC_V2) vs 200 (DEFAULT); tenureScore 2000 on both
        var a = heatBase(10, v2)
        var b = heatBase(10, v21)
        a.offices[2].tenure = 1
        b.offices[2].tenure = 1
        XCTAssertEqual(positionScore(a), 20000 + 32000 + 2000 - 10000)
        XCTAssertEqual(positionScore(b), 20000 + 32000 + 2000 - 2000)
    }

    func testHeat_scoreEquityTruncatesTowardZero() {
        var s = heatBase(0)
        s.firms[1].seats = 1
        s.firms[1].v = -7  // tdiv(-7, 3) = -2 (truncation, not floor -3)
        s.cash = 0
        XCTAssertEqual(positionScore(s), 32000 - 2)
    }

    func testHeat_q12ScoringAndRunOver() {
        var s = heatBase(5)
        s.q = 12
        s.offices[2].tenure = 3
        let (n, ev) = heatPhase(s, r: 9999)
        XCTAssertEqual(n.phase, .runOver)
        XCTAssertEqual(n.q, 12)
        XCTAssertEqual(n.score, 20000 + 32000 + 6000 - 2000)  // heat 2 after cooling
        XCTAssertEqual(ev.last, .runOver(56000))
    }

    // MARK: loyalty, timers, next quarter

    func testHeat_loyaltyDecayThenLossAndIndictmentOrder() {
        var s = heatBase(5)
        s.offices[2].held = 1
        s.offices[2].loyalty = 59
        var n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.offices[2].held, n.offices[2].cooldown, n.offices[2].tenure], [0, 2, 0])  // A1
        s = heatBase(5)
        s.offices[2].held = 1
        s.offices[2].loyalty = 60
        n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.offices[2].held, n.offices[2].loyalty, n.offices[2].tenure], [1, 50, 1])
    }

    func testHeat_timersDecrement() {
        var s = heatBase(5)
        s.firms[1].auditTimer = 2
        s.firms[2].defenseTimer = 3
        s.firms[3].eventMod = -300
        s.firms[3].eventModTimer = 1
        s.firms[0].boost = 1000
        s.firms[0].boostTimer = 1
        s.offices[0].cooldown = 2
        s.growthBp = 700
        s.growthTimer = 1
        s.ltvBp = 3500
        s.ltvTimer = 1
        let n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.firms[1].auditTimer, n.firms[2].defenseTimer], [1, 2])
        XCTAssertEqual([n.firms[3].eventMod, n.firms[3].eventModTimer], [0, 0])
        XCTAssertEqual([n.firms[0].boost, n.firms[0].boostTimer], [0, 0])
        XCTAssertEqual(n.offices[0].cooldown, 1)
        XCTAssertEqual([n.growthBp, n.growthTimer], [200, 0])
        XCTAssertEqual([n.ltvBp, n.ltvTimer], [0, 0])
    }

    func testHeat_twoQuarterTimerSurvivesOneHeatPhase() {
        var s = heatBase(5)
        s.firms[3].eventMod = -200
        s.firms[3].eventModTimer = 2
        let n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.firms[3].eventMod, n.firms[3].eventModTimer], [-200, 1])
    }

    func testHeat_nextQuarterResetsApAndUsedThisQ() {
        var s = heatBase(5)
        s.ap = 0
        s.financeActions = 7
        s.offices[1].usedThisQ = 1
        let n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.q, n.ap, n.financeActions], [2, 2, 0])
        XCTAssertEqual(n.phase, .event)
        XCTAssertEqual(n.offices[1].usedThisQ, 0)
    }

    func testHeat_marginLoopRerunsAfterDivestiture() {
        var s = heatBase(83)
        s.debt = 30000  // D_max 16000 -> after divest collateral 16000 -> D_max 8000
        s.cash = 20000
        let (n, ev) = heatPhase(s, r: 0)
        let nm = names(ev)
        XCTAssertTrue(nm.contains("divestiture"))
        XCTAssertTrue(nm.contains("sweep"))
        XCTAssertTrue(n.debt <= 8000 || n.firms[0].seats == 0)
        XCTAssertEqual(n.bankrupt, 0)
        XCTAssertEqual(n.sCtrlLast, controlledShare(n))
    }

    func testHeat_pureInputUntouched() {
        let s = heatBase(83)
        let h = stateHash(s)
        _ = heatPhase(s, r: 0)
        _ = heatPhase(s)
        XCTAssertEqual(stateHash(s), h)
    }

    // MARK: offices

    func testOffices_captureSpendsInfluenceSetsLoyalty() throws {
        var s = actionsState()
        s.influence = 30
        let (n, ev) = try capture(s, 0)
        XCTAssertEqual([n.offices[0].held, n.offices[0].loyalty, n.influence], [1, 70, 5])
        XCTAssertEqual(ev, [.officeCaptured(0)])
        XCTAssertEqual(rejection(try capture(n, 0)), .officeAlreadyHeld)
        XCTAssertEqual(rejection(try capture(n, 5)), .badOffice)
        XCTAssertEqual(rejection(try capture(n, -1)), .badOffice)
        XCTAssertEqual(rejection(try capture(n, Int.max)), .badOffice)
        XCTAssertEqual(rejection(try capture(n, Int.min)), .badOffice)
    }

    func testOffices_captureCostsByOffice() throws {
        var s = actionsState()
        s.influence = 39
        XCTAssertEqual(rejection(try capture(s, 1)), .insufficientInfluence)
        s.influence = 54
        XCTAssertEqual(rejection(try capture(s, 2)), .insufficientInfluence)
        s.influence = 55
        XCTAssertEqual(try capture(s, 2).0.influence, 0)
        s.influence = 25
        XCTAssertEqual(try capture(s, 0).0.influence, 0)
    }

    func testOffices_recaptureBlockedForCooldownThenAllowed() throws {
        var s = actionsState()
        s.offices[1].held = 1
        s.offices[1].loyalty = 50  // decays to 40 in the Heat phase: lost
        s.influence = 100
        s.phase = .heatDoj
        s = heatPhase(s, r: 9999).0
        XCTAssertEqual([s.offices[1].held, s.offices[1].cooldown], [0, 2])
        XCTAssertEqual(rejection(try capture(s, 1)), .recaptureBlocked)
        for want in [1, 0] {
            s.phase = .heatDoj
            s = heatPhase(s, r: 9999).0
            XCTAssertEqual(s.offices[1].cooldown, want)
            if want == 1 { XCTAssertEqual(rejection(try capture(s, 1)), .recaptureBlocked) }
        }
        s.influence = 100
        let (n, _) = try capture(s, 1)
        XCTAssertEqual(n.offices[1].held, 1)
    }

    func testU15_reinforceCapsAt100_bothPresets() throws {
        for cfg in [v2, v21] {
            var s = actionsState(cfg)
            hold(&s, 0, loyalty: 90, retainer: false)
            let (n, ev) = try reinforce(s, 0)
            XCTAssertEqual([n.offices[0].loyalty, n.cash], [100, 15000])
            XCTAssertEqual(ev, [.reinforced(office: 0, loyalty: 100)])
        }
    }

    func testOffices_reinforceGainByPreset() throws {
        var a = actionsState(v2)  // SPEC_V2 reinforce_gain 25
        hold(&a, 0, loyalty: 40, retainer: false)
        XCTAssertEqual(try reinforce(a, 0).0.offices[0].loyalty, 65)
        var b = actionsState(v21)  // v2.2 default gain 10
        hold(&b, 0, loyalty: 40, retainer: false)
        XCTAssertEqual(try reinforce(b, 0).0.offices[0].loyalty, 50)
    }

    func testOffices_reinforceRules() throws {
        var s = actionsState()
        XCTAssertEqual(rejection(try reinforce(s, 0)), .officeNotHeld)
        XCTAssertEqual(rejection(try reinforce(s, 9)), .badOffice)
        hold(&s, 0, loyalty: 70)
        s.cash = 4999
        XCTAssertEqual(rejection(try reinforce(s, 0)), .insufficientCash)
        s.cash = 5000
        XCTAssertEqual(try reinforce(s, 0).0.cash, 0)
    }

    func testU16_retainerPaidCounterLobby70to60() throws {
        for cfg in [v2, v21] {
            var s = actionsState(cfg)
            hold(&s, 1, loyalty: 70, retainer: true)
            s.offices[1].paid = 1  // retainer paid in settlement
            s.sCtrlLast = 5100
            let (n, ev) = counterLobby(s)
            XCTAssertEqual([n.offices[1].loyalty, n.offices[1].held], [60, 1])
            XCTAssertEqual(ev, [.counterLobby(office: 1, loyalty: 60)])
            // paid: the Heat-phase decay does not apply, so Loyalty stays 60
            let (m, _, lost) = loyaltyDecayAndLoss(n)
            XCTAssertEqual([m.offices[1].loyalty, lost.count], [60, 0])
        }
    }

    func testOffices_counterLobbyHitsHighestCostOfficeAndStacksWithDecay() {
        var s = actionsState()
        hold(&s, 0, loyalty: 70, retainer: false)
        hold(&s, 2, loyalty: 70, retainer: false)
        s.sCtrlLast = 5001
        let (c, _) = counterLobby(s)
        let (n, _, _) = loyaltyDecayAndLoss(c)
        XCTAssertEqual(n.offices[0].loyalty, 60)  // decay only
        XCTAssertEqual(n.offices[2].loyalty, 50)  // counter-lobby -10 and decay -10
    }

    func testOffices_counterLobbyConditions() {
        var s = actionsState()
        hold(&s, 2, loyalty: 70)
        s.sCtrlLast = 5000
        XCTAssertEqual(counterLobby(s).1, [])
        s.sCtrlLast = 5100
        s.firms[3].seats = 2  // A9: C4 player-controlled -> no counter-lobby
        XCTAssertEqual(counterLobby(s).1, [])
        s.firms[3].seats = 0
        XCTAssertEqual(counterLobby(s).0.offices[2].loyalty, 60)
        s.cfg.calibration = true
        XCTAssertEqual(counterLobby(s).1, [])
        s.cfg.calibration = false
        s.offices[2].held = 0
        XCTAssertEqual(counterLobby(s).1, [])  // no held office
        hold(&s, 2, loyalty: 5)
        XCTAssertEqual(counterLobby(s).0.offices[2].loyalty, 0)  // floor 0
    }

    func testOffices_retainerPrearmA11() throws {
        var s = actionsState()
        let (a, ev) = try setRetainer(s, 1, true)  // pre-arm while not held
        XCTAssertEqual(a.offices[1].retainerOn, 1)
        XCTAssertEqual(ev, [.retainerSet(office: 1, on: 1)])
        s = a
        s.influence = 40
        s = try capture(s, 1).0
        XCTAssertEqual([s.offices[1].held, s.offices[1].retainerOn, s.offices[1].loyalty], [1, 1, 70])
        XCTAssertEqual(try setRetainer(s, 1, false).0.offices[1].retainerOn, 0)
        XCTAssertEqual(rejection(try setRetainer(s, 3, true)), .badOffice)
        XCTAssertEqual(rejection(try setRetainer(s, -1, true)), .badOffice)
    }

    func testOffices_unpaidNewOfficeDecaysInFirstHeatPhase() throws {
        var s = actionsState()
        s.influence = 40
        s = try capture(s, 1).0
        s.phase = .heatDoj
        let n = heatPhase(s, r: 9999).0
        XCTAssertEqual([n.offices[1].loyalty, n.offices[1].tenure], [60, 1])
    }

    func testOffices_loyaltyNeverNegativeAndPure() {
        var s = actionsState()
        hold(&s, 2, loyalty: 5, retainer: false)
        let (n, _, lost) = loyaltyDecayAndLoss(s)
        XCTAssertEqual([n.offices[2].loyalty, n.offices[2].held], [0, 0])
        XCTAssertEqual(lost, [2])
        XCTAssertEqual([s.offices[2].loyalty, s.offices[2].held], [5, 1])
        XCTAssertEqual(n.offices[2].cooldown, 2)
    }

    func testOffices_loyaltyLossThresholdIsStrictlyBelow50() {
        var s = actionsState()
        hold(&s, 0, loyalty: 60, retainer: false)  // decays to 50: kept
        hold(&s, 1, loyalty: 59, retainer: false)  // decays to 49: lost
        hold(&s, 2, loyalty: 49, retainer: true)
        s.offices[2].paid = 1  // paid, no decay, but 49 < 50: lost
        let (n, ev, lost) = loyaltyDecayAndLoss(s)
        XCTAssertEqual(lost, [1, 2])
        XCTAssertEqual([n.offices[0].held, n.offices[1].held, n.offices[2].held], [1, 0, 0])
        XCTAssertEqual(ev, [.officeLost(1), .officeLost(2)])
    }

    func testOffices_tenureTick() {
        var s = actionsState()
        hold(&s, 0)
        hold(&s, 2)
        s.offices[0].tenure = 4
        let n = tenureTick(s)
        XCTAssertEqual(n.offices.map { $0.tenure }, [5, 0, 1])
    }

    // MARK: lobby and PR

    func testOffices_lobbyRulesAndCap() throws {
        var s = actionsState()
        XCTAssertEqual(rejection(try lobby(s, 999)), .lobbyTooSmall)
        XCTAssertEqual(rejection(try lobby(s, Int.min)), .lobbyTooSmall)
        XCTAssertEqual(rejection(try lobby(s, 20001)), .insufficientCash)
        XCTAssertEqual(rejection(try lobby(s, Int.max)), .insufficientCash)
        let (n, ev) = try lobby(s, 4000)
        XCTAssertEqual(ev, [.lobby(spent: 4000, influence: 9)])
        XCTAssertEqual([n.influence, n.cash], [19, 16000])
        s.heat = 50
        XCTAssertEqual(try lobby(s, 15000).1, [.lobby(spent: 15000, influence: 15)])  // Xe = 10000 -> 15
        s.influence = 99
        XCTAssertEqual(try lobby(s, 20000).0.influence, 100)
        s.cash = 1000
        XCTAssertEqual(try lobby(s, 1000).0.cash, 0)  // exactly lobbyMin == cash
    }

    func testU12_prSpinSixQuartersAndOncePerQuarter() throws {
        for cfg in [v2, v21] {
            var s = actionsState(cfg)
            s.cash = 1_000_000
            var seen: [Int] = []
            for _ in 0..<6 {
                s.heat = 90  // keep Heat from clamping the reduction
                let (n, ev) = try prSpin(s)
                if case .prSpin(let a) = ev[0] { seen.append(a) }
                XCTAssertEqual(rejection(try prSpin(n)), .prUsedThisQuarter)
                s = nextQuarter(n)
            }
            XCTAssertEqual(seen, [15, 12, 9, 6, 3, 3])
        }
    }

    func testU12_prEveryOtherQuarter() throws {
        var s = actionsState()
        s.cash = 1_000_000
        var seen: [Int] = []
        for k in 0..<7 {
            if k % 2 == 0 {
                s.heat = 90
                let (n, ev) = try prSpin(s)
                if case .prSpin(let a) = ev[0] { seen.append(a) }
                s = n
            }
            s = nextQuarter(s)
        }
        XCTAssertEqual(seen, [15, 12, 9, 9])
    }

    func testOffices_prHeatFloorCostAndCashCheckBeforeOncePerQuarter() throws {
        var s = actionsState()
        s.heat = 4
        let (n, _) = try prSpin(s)
        XCTAssertEqual([n.heat, n.cash], [0, 12000])
        XCTAssertEqual(n.prLog, [1])
        s.cash = 7999
        XCTAssertEqual(rejection(try prSpin(s)), .insufficientCash)
        var t = n
        t.cash = 0
        XCTAssertEqual(rejection(try prSpin(t)), .insufficientCash)  // cash check comes first
    }

    // MARK: powers

    func testU11_quashThreeUsesThenRejected() throws {
        var s = actionsState()
        hold(&s, 1)
        s.cash = 500_000
        var got: [Int] = []
        for _ in 0..<3 {
            s.heat = 50
            let (n, ev) = try usePower(s, 1)
            guard case .quashProbe(let a) = ev[0] else { return XCTFail("expected quashProbe") }
            got.append(a)
            XCTAssertEqual(n.heat, 50 - a)
            XCTAssertEqual(rejection(try usePower(n, 1)), .powerUsedThisQuarter)
            s = nextQuarter(n)
        }
        XCTAssertEqual(got, [15, 10, 5])
        let h = stateHash(s)
        XCTAssertEqual(rejection(try usePower(s, 1)), .powerCapReached)
        XCTAssertEqual(stateHash(s), h)
        XCTAssertEqual([s.quashUses, s.offices[1].uses], [3, 3])
    }

    func testOffices_quashNeedsCashAndHeatFloor() throws {
        var s = actionsState()
        hold(&s, 1)
        s.cash = 7999
        XCTAssertEqual(rejection(try usePower(s, 1)), .insufficientCash)
        s.cash = 8000
        s.heat = 3
        let (n, _) = try usePower(s, 1)
        XCTAssertEqual([n.heat, n.cash], [0, 0])
    }

    func testU11_subsidyThirdUseRejected() throws {
        var s = actionsState()
        hold(&s, 2)
        for _ in 0..<2 {
            s.heat = 10
            let cash = s.cash
            let (n, ev) = try usePower(s, 2)
            XCTAssertEqual([n.cash, n.heat], [cash + 12000, 25])
            XCTAssertEqual(ev, [.emergencySubsidy(12000)])
            s = nextQuarter(n)
        }
        let h = stateHash(s)
        XCTAssertEqual(rejection(try usePower(s, 2)), .powerCapReached)
        XCTAssertEqual(stateHash(s), h)
        XCTAssertEqual(s.subsidyUses, 2)
    }

    func testOffices_powerRequiresOfficeHeld() {
        let s = actionsState()
        for o in 0...2 { XCTAssertEqual(rejection(try usePower(s, o, target: 1)), .officeNotHeld) }
        XCTAssertEqual(rejection(try usePower(s, 3)), .badOffice)
        XCTAssertEqual(rejection(try usePower(s, Int.min)), .badOffice)
    }

    func testOffices_targetedAuditRulesA8() throws {
        var s = actionsState()
        hold(&s, 0)
        s.cash = 100_000
        XCTAssertEqual(rejection(try usePower(s, 0)), .badTarget)
        XCTAssertEqual(rejection(try usePower(s, 0, target: 9)), .badTarget)
        XCTAssertEqual(rejection(try usePower(s, 0, target: -1)), .badTarget)
        XCTAssertEqual(rejection(try usePower(s, 0, target: Int.max)), .badTarget)
        XCTAssertEqual(rejection(try usePower(s, 0, target: 0)), .targetControlled)
        s.firms[1].seats = 1  // minority-held is allowed
        let (n, ev) = try usePower(s, 0, target: 1)
        XCTAssertEqual(ev, [.targetedAudit(1)])
        XCTAssertEqual([n.heat, n.firms[1].auditTimer], [13, 2])
        XCTAssertEqual(rejection(try usePower(n, 0, target: 2)), .powerUsedThisQuarter)
    }

    func testOffices_auditTimerLastsTwoHeatPhases() throws {
        var s = actionsState()
        hold(&s, 0)
        s = try usePower(s, 0, target: 3).0
        XCTAssertEqual(s.firms[3].auditTimer, 2)
        s.phase = .heatDoj
        s = heatPhase(s, r: 9999).0
        XCTAssertEqual(s.firms[3].auditTimer, 1)
        s.phase = .heatDoj
        s = heatPhase(s, r: 9999).0
        XCTAssertEqual(s.firms[3].auditTimer, 0)
    }

    func testOffices_powerRejectionOrderUsedBeforeCap() throws {
        var s = actionsState()
        hold(&s, 1)
        s.offices[1].uses = 3
        s.offices[1].usedThisQ = 1
        XCTAssertEqual(rejection(try usePower(s, 1)), .powerUsedThisQuarter)
        s.offices[1].usedThisQ = 0
        XCTAssertEqual(rejection(try usePower(s, 1)), .powerCapReached)
        hold(&s, 0)
        s.offices[0].uses = 99  // Regulator has no cap (0 = none)
        XCTAssertNotNil(ok(try usePower(s, 0, target: 1)))
    }

    // MARK: Python parity vectors

    private func check(_ r: Result<(GameState, [Event]), RejectReason>, _ e: [String: Any], _ tag: String) {
        if let reason = e["r"] as? String {
            if case .failure(let err) = r { XCTAssertEqual(err.rawValue, reason, tag) } else { XCTFail("expected rejection \(reason): \(tag)") }
            return
        }
        guard case .success(let (ns, ev)) = r else { return XCTFail("unexpected rejection: \(tag)") }
        XCTAssertEqual(stateHash(ns), e["h"] as! String, tag)
        XCTAssertEqual(ev.map { $0.tag }, e["ev"] as! [String], tag)
    }

    func testOfficesHeat_officesPythonParityVectors() throws {
        let root = try TestPaths.jsonFixture("offices_vectors.json") as! [String: [[String: Any]]]
        var accepted = 0
        var rejected = 0
        var skippedPythonRaised = 0
        for preset in ["SPEC_V2", "DEFAULT"] {
            for (n, row) in root[preset]!.enumerated() {
                let s = StateSpec.state(row["spec"] as! [String: Any], preset)
                for op in row["ops"] as! [[Any]] {
                    let name = op[0] as! String
                    let args = op[1] as! [Any]
                    guard let e = op[2] as? [String: Any] else { skippedPythonRaised += 1; continue }  // Python raised a non-Rejected error
                    let tag = "\(preset)#\(n) \(name) \(args)"
                    if e["r"] != nil { rejected += 1 } else { accepted += 1 }
                    switch name {
                    case "capture":
                        check(Result { () throws(RejectReason) in try capture(s, StateSpec.int(args[0])) }, e, tag)
                    case "reinforce":
                        check(Result { () throws(RejectReason) in try reinforce(s, StateSpec.int(args[0])) }, e, tag)
                    case "set_retainer":
                        check(Result { () throws(RejectReason) in try setRetainer(s, StateSpec.int(args[0]), args[1] as! Bool) }, e, tag)
                    case "use_power":
                        let t: Int? = args[1] is NSNull ? nil : StateSpec.int(args[1])
                        check(Result { () throws(RejectReason) in try usePower(s, StateSpec.int(args[0]), target: t) }, e, tag)
                    case "lobby":
                        check(Result { () throws(RejectReason) in try lobby(s, StateSpec.int(args[0])) }, e, tag)
                    case "pr_spin":
                        check(Result { () throws(RejectReason) in try prSpin(s) }, e, tag)
                    case "counter_lobby":
                        check(.success(counterLobby(s)), e, tag)
                    case "loyalty_decay_and_loss":
                        let (ns, ev, lost) = loyaltyDecayAndLoss(s)
                        XCTAssertEqual(stateHash(ns), e["h"] as! String, tag)
                        XCTAssertEqual(ev.map { $0.tag }, e["ev"] as! [String], tag)
                        XCTAssertEqual(lost, (e["lost"] as! [NSNumber]).map { $0.intValue }, tag)
                    case "tenure_tick":
                        XCTAssertEqual(stateHash(tenureTick(s)), e["h"] as! String, tag)
                    default:
                        XCTFail("unknown op \(name)")
                    }
                }
            }
        }
        // Vacuous-skip guard: Python raised a non-Rejected error on none of the office vectors today.
        XCTAssertEqual(skippedPythonRaised, 0, "office vectors skipped because Python raised")
        XCTAssertGreaterThan(accepted, 4000)
        XCTAssertGreaterThan(rejected, 8000)
    }

    func testOfficesHeat_heatPythonParityVectors() throws {
        let root = try TestPaths.jsonFixture("heat_vectors.json") as! [String: [[String: Any]]]
        var phases = 0
        var hits = 0
        var indictments = 0
        var bankruptcies = 0
        var lostScores = 0
        var rowsWithoutScores = 0
        for preset in ["SPEC_V2", "DEFAULT"] {
            for (n, row) in root[preset]!.enumerated() {
                var s = StateSpec.state(row["spec"] as! [String: Any], preset)
                s.phase = .heatDoj
                let tag = "\(preset)#\(n)"
                if let e = row["position_score"] as? NSNumber {
                    XCTAssertEqual(positionScore(s), e.intValue, tag)
                    XCTAssertEqual(lostRunScore(s), (row["lost_run_score"] as! NSNumber).intValue, tag)
                    XCTAssertEqual(finalScore(s), (row["final_score"] as! NSNumber).intValue, tag)
                    XCTAssertEqual(controlledShare(s), (row["controlled_share"] as! NSNumber).intValue, tag)
                    if lostRunScore(s) < 0 { lostScores += 1 }
                } else {
                    rowsWithoutScores += 1
                }
                let d = row["divest"] as! [String: Any]
                let (ds, dev, di) = divest(s)
                XCTAssertEqual(stateHash(ds), d["h"] as! String, "divest \(tag)")
                XCTAssertEqual(dev.map { $0.tag }, d["ev"] as! [String], "divest ev \(tag)")
                XCTAssertEqual(di, (d["i"] as? NSNumber)?.intValue, "divest i \(tag)")
                for dec in row["decrement"] as! [[Any]] {
                    let sf = (dec[0] as! [NSNumber]).map { $0.intValue }
                    let so = (dec[1] as! [NSNumber]).map { $0.intValue }
                    XCTAssertEqual(stateHash(decrementTimers(s, skipFirms: sf, skipOffices: so)), dec[2] as! String, "decrement \(tag)")
                }
                for hp in row["heat_phase"] as! [[String: Any]] {
                    let r = (hp["r"] as? NSNumber)?.intValue
                    let (ns, ev) = heatPhase(s, r: r)
                    XCTAssertEqual(stateHash(ns), hp["h"] as! String, "heat_phase \(tag) r=\(String(describing: r))\n\(canonicalJSON(ns))")
                    XCTAssertEqual(ev.map { $0.tag }, hp["ev"] as! [String], "heat_phase ev \(tag) r=\(String(describing: r))")
                    phases += 1
                    if ev.contains(where: { if case .divestiture = $0 { return true } else { return false } }) { hits += 1 }
                    if ns.indicted == 1 { indictments += 1 }
                    if ns.bankrupt == 1 { bankruptcies += 1 }
                }
            }
        }
        // Vacuous-skip guard: every heat row carries the score block today.
        XCTAssertEqual(rowsWithoutScores, 0, "heat rows without position_score (score checks skipped)")
        XCTAssertGreaterThan(phases, 2000)
        XCTAssertGreaterThan(hits, 150, "vectors must exercise divestiture")
        XCTAssertGreaterThan(indictments, 50)
        XCTAssertGreaterThan(bankruptcies, 20)
        XCTAssertGreaterThan(lostScores, 50)
    }

    // MARK: lost-run score fixtures (PO rule, spec 6.11)

    func testHeat_lostRunScore_positiveSScoresZero_negativeSScoresS() {
        var pos = heatBase(5)
        pos.indicted = 1
        XCTAssertGreaterThan(positionScore(pos), 0)
        XCTAssertEqual(lostRunScore(pos), 0)
        var neg = heatBase(5)
        neg.bankrupt = 1
        neg.debt = 90000
        XCTAssertLessThan(positionScore(neg), 0)
        XCTAssertEqual(lostRunScore(neg), positionScore(neg))
        XCTAssertEqual(lostRunScore(neg), 20000 + 32000 - 90000 - 5000)
        var zero = heatBase(0)
        zero.cash = 0
        for i in 0..<zero.firms.count { zero.firms[i].seats = 0 }
        XCTAssertEqual(lostRunScore(zero), 0)
    }
}
