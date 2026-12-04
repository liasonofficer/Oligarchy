import XCTest
import Foundation
@testable import MVEEngine

/// S7: reducer and phase machine. Hand-pinned cases mirror tools/mve_ref/tests/test_engine.py; parity tests
/// replay Fixtures/engine_vectors.json (reduce on every phase with in-range, boundary, hostile and malformed
/// actions) and the cov/ random-play files (every attempted action, accepted or rejected).
final class EngineTests: XCTestCase {

    private let v2 = Config.specV2
    private let deck8 = [8] + [1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12]
    private let hostile: [Int] = [Int.max, Int.min, Int.max - 1, Int.min + 1, 1 << 62, -(1 << 62),
                                  10_000_000_000_000_000, -10_000_000_000_000_000, -1, 4_000_000_000]

    /// Fresh SPEC_V2 game advanced to the finance (event A) or actions phase.
    private func financeState(_ cfg: Config = .specV2) -> GameState {
        var s = newGame(seed: 1, config: cfg)
        s = reduce(s, .chooseEvent("A")).0
        return s
    }

    private func actionsState(_ cfg: Config = .specV2) -> GameState {
        reduce(financeState(cfg), .endFinance).0
    }

    private func reason(_ ev: [Event]) -> RejectReason? {
        if ev.count == 1, case .rejected(let r) = ev[0] { return r }
        return nil
    }

    private func isRejected(_ ev: [Event]) -> Bool {
        ev.contains { if case .rejected = $0 { return true } else { return false } }
    }

    /// Assert the action is rejected with `why`, and that the returned state is byte-identical (hash and value).
    private func assertRejected(_ s: GameState, _ a: Action, _ why: RejectReason,
                                file: StaticString = #filePath, line: UInt = #line) {
        let (n, ev) = reduce(s, a)
        XCTAssertEqual(reason(ev), why, "\(a)", file: file, line: line)
        XCTAssertEqual(stateHash(n), stateHash(s), "\(a)", file: file, line: line)
        XCTAssertEqual(n, s, "\(a)", file: file, line: line)
    }

    private func run(_ s0: GameState, _ actions: [Action]) -> (GameState, [Event]) {
        var s = s0
        var log: [Event] = []
        for a in actions {
            let (n, ev) = reduce(s, a)
            s = n
            log.append(contentsOf: ev)
        }
        return (s, log)
    }

    // MARK: U8 full quarter

    func testU8_fullQuarterViaReduce() {
        let s0 = newGame(seed: 1, config: v2, deck: deck8)
        let actions: [Action] = [.chooseEvent("A"), .setStance(firm: 0, stance: stancePredatory), .borrow(5000),
                                 .endFinance, .lobby(4000), .buySeat(firm: 1), .advance]
        let (s, log) = run(s0, actions)
        XCTAssertFalse(isRejected(log))
        XCTAssertEqual(s.firms.map { $0.share }, [2393, 1901, 2854, 2852])
        XCTAssertEqual(s.firms.map { $0.pi }, [2928, 2132, 4657, 5236])
        XCTAssertEqual(s.firms.map { $0.v }, [40272, 29748, 62328, 69372])
        XCTAssertEqual(s.cash, 6729)
        XCTAssertEqual(s.debt, 5000)
        XCTAssertEqual(s.influence, 19)
        XCTAssertEqual(s.heat, 5)
        XCTAssertEqual(s.q, 2)
        XCTAssertEqual(dMax(s), 18382)
        XCTAssertEqual(s.phase, .event)
        XCTAssertEqual(s.ap, 2)
        XCTAssertEqual(s.financeActions, 0)
        // 12 RNG draws: 11 shuffle + 1 DOJ
        var ref = SplitMix64(state: 1)
        _ = shuffle12(&ref)
        _ = ref.bounded(10000)
        XCTAssertEqual(s.rngState, ref.state)
        XCTAssertEqual(s.dojRolls, 1)
        // event order of the quarter
        let names = log.map { String($0.tag.split(separator: ":")[0]) }
        XCTAssertEqual(Array(names.prefix(4)), ["eventDrawn", "event", "stanceSet", "borrowed"])
        XCTAssertTrue(names.contains("dojRoll"))
    }

    func testEngine_p7SeedReplayTwiceSameHash() {
        let acts: [Action] = [.chooseEvent("B"), .borrow(3000), .endFinance, .lobby(2000), .endActions]
        let a = replay(seed: 1, actions: acts, config: v2)
        let b = replay(seed: 1, actions: acts, config: v2)
        XCTAssertEqual(stateHash(a.0), stateHash(b.0))
        XCTAssertEqual(a.1, b.1)
        XCTAssertEqual(stateHash(newGame(seed: 1, config: v2)), stateHash(newGame(seed: 1, config: v2)))
        let raw = acts.map { $0.scalars }
        XCTAssertEqual(stateHash(replay(seed: 1, rawActions: raw, config: v2).0), stateHash(a.0))
    }

    // MARK: phase machine

    func testEngine_phaseOrderAndWrongPhaseRejected() {
        var s = newGame(seed: 1, config: v2)
        XCTAssertEqual(s.phase, .event)
        XCTAssertEqual(s.q, 0)
        let wrong: [Action] = [.borrow(1), .lobby(1000), .advance, .endFinance, .prSpin, .endActions,
                               .setStance(firm: 0, stance: 0), .buySeat(firm: 1)]
        for a in wrong { assertRejected(s, a, .wrongPhase) }
        s = reduce(s, .chooseEvent("A")).0
        XCTAssertEqual(s.phase, .finance)
        XCTAssertEqual(s.q, 1)  // first-quarter rule: q 0 -> 1 on the first chooseEvent
        for a: Action in [.lobby(1000), .advance, .endActions, .prSpin, .chooseEvent("A"), .captureOffice(0)] {
            assertRejected(s, a, .wrongPhase)
        }
        s = reduce(s, .endFinance).0
        XCTAssertEqual(s.phase, .actions)
        for a: Action in [.borrow(100), .repay(1), .setStance(firm: 0, stance: 1), .setRetainer(office: 0, on: true),
                          .endFinance, .chooseEvent("A")] {
            assertRejected(s, a, .wrongPhase)
        }
        s = reduce(s, .endActions).0
        XCTAssertEqual(s.phase, .event)
        XCTAssertEqual(s.q, 2)
        // non-player phases accept nothing
        for p in [Phase.aiRivals, .settlement, .heatDoj, .runOver] {
            var t = s
            t.phase = p
            for a: Action in [.advance, .endActions, .chooseEvent("A"), .endFinance, .borrow(1), .lobby(1000)] {
                assertRejected(t, a, .wrongPhase)
            }
        }
    }

    func testEngine_firstQuarterQ0To1AndCardIndex() {
        var s = newGame(seed: 1, config: v2, deck: deck8)
        XCTAssertEqual(currentCard(s), 8)  // q == 0 is about to play Q1
        let r = reduce(s, .chooseEvent("A"))
        XCTAssertEqual(r.0.q, 1)
        XCTAssertEqual(r.1.first, .eventDrawn(card: 8, choice: .a))
        XCTAssertEqual(r.0.cash, s.cash - 3000)  // card 8 option A costs 3000
        s = r.0
        XCTAssertEqual(currentCard(s), 8)
        s = run(s, [.endFinance, .advance]).0
        XCTAssertEqual(s.q, 2)
        XCTAssertEqual(currentCard(s), 1)  // deck[q - 1]
    }

    func testEngine_choiceNotOfferedAndCalibrationBypass() {
        // card 12 is a single non-choice (A): B is not offered
        let s12 = newGame(seed: 1, config: v2, deck: [12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
        assertRejected(s12, .chooseEvent("B"), .choiceNotOffered)
        XCTAssertFalse(isRejected(reduce(s12, .chooseEvent("A")).1))
        // unaffordable A -> only B
        var s = newGame(seed: 1, config: v2, deck: deck8)
        s.cash = 2999
        assertRejected(s, .chooseEvent("A"), .choiceNotOffered)
        XCTAssertFalse(isRejected(reduce(s, .chooseEvent("B")).1))
        // junk strings are not offered either
        for c in ["", "a", "C", "AB", "A "] { assertRejected(s, .chooseEvent(c), .choiceNotOffered) }
        // calibration: both options always offered and the card is NOT resolved
        var c = v2
        c.calibration = true
        var sc = newGame(seed: 1, config: c, deck: deck8)
        sc.cash = 100
        let (n, ev) = reduce(sc, .chooseEvent("A"))
        XCTAssertEqual(ev, [.eventDrawn(card: 8, choice: .a)])
        XCTAssertEqual(n.cash, 100)
        XCTAssertEqual(n.phase, .finance)
        XCTAssertEqual(n.q, 1)
        XCTAssertFalse(isRejected(reduce(sc, .chooseEvent("B")).1))
        assertRejected(sc, .chooseEvent("C"), .choiceNotOffered)
    }

    func testEngine_financeCap17thRejected() {
        var s = financeState()
        for k in 0..<16 {
            let (n, ev) = reduce(s, .setRetainer(office: 0, on: k % 2 == 0))
            XCTAssertFalse(isRejected(ev))
            s = n
        }
        XCTAssertEqual(s.financeActions, 16)
        assertRejected(s, .setStance(firm: 0, stance: stancePredatory), .financeCapReached)
        assertRejected(s, .borrow(1), .financeCapReached)
        assertRejected(s, .repay(1), .financeCapReached)
        assertRejected(s, .setRetainer(office: 0, on: true), .financeCapReached)
        // the cap check comes before argument checks (hostile args too), and endFinance is still allowed
        assertRejected(s, .borrow(Int.max), .financeCapReached)
        XCTAssertEqual(reduce(s, .endFinance).0.phase, .actions)
        // a rejected finance action does not consume a slot
        var t = financeState()
        t = reduce(t, .borrow(Int.max)).0
        XCTAssertEqual(t.financeActions, 0)
    }

    func testEngine_financeRules() {
        var s = financeState()
        assertRejected(s, .setStance(firm: 1, stance: stancePredatory), .firmNotControlled)
        assertRejected(s, .setStance(firm: 9, stance: stancePredatory), .badFirm)
        assertRejected(s, .setStance(firm: 0, stance: 7), .badStance)
        assertRejected(s, .borrow(16001), .borrowOutOfRange)
        assertRejected(s, .borrow(0), .borrowOutOfRange)
        assertRejected(s, .repay(1), .repayOutOfRange)
        s = reduce(s, .borrow(16000)).0
        XCTAssertEqual(s.cash, 36000)
        XCTAssertEqual(s.debt, 16000)
        s = reduce(s, .repay(6000)).0
        XCTAssertEqual(s.cash, 30000)
        XCTAssertEqual(s.debt, 10000)
        assertRejected(s, .repay(10001), .repayOutOfRange)
        s = reduce(s, .setStance(firm: 0, stance: stancePredatory)).0
        XCTAssertEqual(s.firms[0].stance, stancePredatory)
        XCTAssertEqual(s.financeActions, 3)
    }

    func testEngine_apLimitTwoActions() {
        var s = actionsState()
        s = reduce(s, .lobby(1000)).0
        XCTAssertEqual(s.ap, 1)
        s = reduce(s, .lobby(1000)).0
        XCTAssertEqual(s.ap, 0)
        assertRejected(s, .lobby(1000), .noActionPoints)
        // AP check comes before action-specific/argument checks
        assertRejected(s, .buySeat(firm: 99), .noActionPoints)
        assertRejected(s, .captureOffice(Int.max), .noActionPoints)
        assertRejected(s, .prSpin, .noActionPoints)
        XCTAssertEqual(reduce(s, .endActions).0.q, 2)  // advance is still allowed with 0 AP
        // a rejected AP action does not spend AP
        var t = actionsState()
        t = reduce(t, .captureOffice(Int.max)).0
        XCTAssertEqual(t.ap, 2)
    }

    func testEngine_A14_unaffordableActionsRejected() {
        var s = actionsState()
        s.cash = 100
        assertRejected(s, .lobby(1000), .insufficientCash)
        assertRejected(s, .buySeat(firm: 1), .insufficientCash)
        assertRejected(s, .prSpin, .insufficientCash)
        s.influence = 24
        assertRejected(s, .captureOffice(0), .insufficientInfluence)
        assertRejected(s, .lobby(999), .lobbyTooSmall)
        assertRejected(s, .reinforce(0), .officeNotHeld)
        assertRejected(s, .usePower(office: 0, target: 1), .officeNotHeld)
    }

    // MARK: buySeat (U5, U7, U17)

    func testU5_buySeatPrefixOrderAndPrices() {
        var s = actionsState()
        s.cash = 100_000
        var (n, ev) = reduce(s, .buySeat(firm: 1))
        XCTAssertEqual(ev.first, .seatBought(firm: 1, seatNo: 1, price: 13200))
        XCTAssertEqual(n.firms[1].seats, 1)
        XCTAssertEqual(n.cash, 86800)
        XCTAssertEqual(n.heat, 5)
        s = n
        (n, ev) = reduce(s, .buySeat(firm: 1))
        XCTAssertEqual(ev.first, .seatBought(firm: 1, seatNo: 2, price: 16800))
        XCTAssertEqual(n.firms[1].seats, 2)
        XCTAssertEqual(n.heat, 17)  // +12 on gaining control
        XCTAssertEqual(n.firms[1].stance, stanceStandard)
        XCTAssertEqual(ev.last, .controlGained(1))
        XCTAssertEqual(n.ap, 0)
    }

    func testU5_seat2HotPriceAndAuditedDiscount() {
        var s = actionsState()
        s.cash = 100_000
        s.firms[1].seats = 1
        s.heat = 50
        XCTAssertEqual(reduce(s, .buySeat(firm: 1)).1.first, .seatBought(firm: 1, seatNo: 2, price: 20400))
        s.heat = 5
        s.firms[1].auditTimer = 2
        s.firms[1].seats = 0
        XCTAssertEqual(reduce(s, .buySeat(firm: 1)).1.first, .seatBought(firm: 1, seatNo: 1, price: 11220))
    }

    func testU17_seat3NeedsFifteenInfluenceAndNeverBeforeSeat2() {
        var s = actionsState()
        s.cash = 100_000
        // C2 with 0 seats: the first purchase is seat 1; a seat-index argument is malformed
        let (_, ev0) = reduce(s, raw: [.string("buySeat"), .int(1), .int(3)])
        XCTAssertEqual(reason(ev0), .malformedAction)
        XCTAssertEqual(reduce(s, .buySeat(firm: 1)).1.first, .seatBought(firm: 1, seatNo: 1, price: 13200))
        s.influence = 14
        s.firms[1].seats = 2
        assertRejected(s, .buySeat(firm: 1), .insufficientInfluence)
        s.influence = 15
        let (n, ev) = reduce(s, .buySeat(firm: 1))
        XCTAssertEqual(ev.first, .seatBought(firm: 1, seatNo: 3, price: 12000))
        XCTAssertEqual(n.influence, 0)
        XCTAssertEqual(n.firms[1].seats, 3)
        var t = n
        t.ap = 1
        assertRejected(t, .buySeat(firm: 1), .allSeatsHeld)
    }

    func testEngine_buyUnderDivestLockRejected() {
        var s = actionsState()
        s.cash = 100_000
        s.firms[1].divestLock = 2
        assertRejected(s, .buySeat(firm: 1), .divestLock)
        s.firms[1].divestLock = 0
        XCTAssertFalse(isRejected(reduce(s, .buySeat(firm: 1)).1))
    }

    func testEngine_seat2AfterDivestitureCosts18Heat() {
        var s = actionsState()
        s.cash = 100_000
        s.firms[1].seats = 1
        s.firms[1].everDivested = 1
        XCTAssertEqual(reduce(s, .buySeat(firm: 1)).0.heat, 5 + 18)
    }

    func testU7_priceBasisUsesFundNotFlooredV() {
        var s = actionsState()
        s.cash = 100_000
        s.firms[2].v = 15000
        s.firms[2].fund = 69864
        XCTAssertEqual(reduce(s, .buySeat(firm: 2)).1.first, .seatBought(firm: 2, seatNo: 1, price: 25616))
    }

    func testEngine_c3DefenseTimer() {
        var s = actionsState()
        s.cash = 100_000
        s = reduce(s, .buySeat(firm: 2)).0
        XCTAssertEqual(s.firms[2].defenseTimer, 3)
        s = reduce(s, .advance).0
        // AI phase saw the timer: C3 Predatory persists in state; timer now 2
        XCTAssertEqual(s.firms[2].stance, stancePredatory)
        XCTAssertEqual(s.firms[2].defenseTimer, 2)
        // not set when C3 already controlled
        var t = actionsState()
        t.cash = 100_000
        t.firms[2].seats = 2
        t = reduce(t, .buySeat(firm: 2)).0
        XCTAssertEqual(t.firms[2].defenseTimer, 0)
    }

    func testEngine_aiRivalsStances() {
        var s = actionsState()
        s.firms[2].share = 2400
        s.firms[3].share = 3600
        s.firms[1].stance = stancePredatory  // an independent firm's stance is reset by the AI
        XCTAssertEqual(aiRivals(s).0.firms.map { $0.stance }, [0, 0, stancePredatory, 0])
        s.firms[2].share = 3000
        XCTAssertEqual(aiRivals(s).0.firms[2].stance, stanceStandard)
        s.firms[2].defenseTimer = 1
        XCTAssertEqual(aiRivals(s).0.firms[2].stance, stancePredatory)
        // the player's controlled firm keeps its stance; calibration: C3 never Predatory
        s.firms[0].stance = stanceGouge
        XCTAssertEqual(aiRivals(s).0.firms[0].stance, stanceGouge)
        s.cfg.calibration = true
        XCTAssertEqual(aiRivals(s).0.firms[2].stance, stanceStandard)
    }

    func testEngine_counterLobbyRunsInAiPhase() {
        var s = actionsState()
        s.offices[2].held = 1
        s.offices[2].loyalty = 80
        s.offices[2].retainerOn = 1
        s.sCtrlLast = 9000  // above counterLobbyShareAbove
        let (n, ev) = reduce(s, .advance)
        XCTAssertTrue(ev.contains { if case .counterLobby = $0 { return true } else { return false } })
        XCTAssertLessThan(n.offices[2].loyalty, 80)
    }

    // MARK: offices through the reducer

    func testEngine_officeVerbsChargeAP() {
        var s = actionsState()
        s.influence = 100
        s = reduce(s, .captureOffice(0)).0
        XCTAssertEqual(s.offices[0].held, 1)
        XCTAssertEqual(s.ap, 1)
        XCTAssertEqual(s.influence, 100 - v2.captureCost[0])
        s = reduce(s, .reinforce(0)).0
        XCTAssertEqual(s.ap, 0)
        assertRejected(s, .captureOffice(1), .noActionPoints)
    }

    func testEngine_usePowerThroughReducer() {
        var s = actionsState()
        s.offices[0].held = 1
        s.offices[0].loyalty = 100
        assertRejected(s, .usePower(office: 0, target: nil), .badTarget)
        assertRejected(s, .usePower(office: 0, target: 0), .targetControlled)
        let (n, ev) = reduce(s, .usePower(office: 0, target: 1))
        XCTAssertEqual(ev, [.targetedAudit(1)])
        XCTAssertEqual(n.firms[1].auditTimer, v2.auditTimer)
        XCTAssertEqual(n.ap, 1)
        assertRejected(n, .usePower(office: 0, target: 1), .powerUsedThisQuarter)
    }

    func testEngine_prSpinOncePerQuarter() {
        var s = actionsState()
        s = reduce(s, .prSpin).0
        XCTAssertEqual(s.prLog, [1])
        assertRejected(s, .prSpin, .prUsedThisQuarter)
    }

    func testU11_thirdSubsidyAndQuashCapsThroughReducer() {
        var s = newGame(seed: 1, config: v2)
        s.offices[2].held = 1
        s.offices[2].loyalty = 100
        s.offices[2].retainerOn = 1
        s.offices[1].held = 1
        s.offices[1].loyalty = 100
        var subsidies = 0
        for q in 1...4 {
            s = reduce(s, .chooseEvent("B")).0
            s = reduce(s, .endFinance).0
            let (n, ev) = reduce(s, .usePower(office: 2, target: nil))
            if q <= 2 {
                XCTAssertEqual(ev, [.emergencySubsidy(v2.subsidyCash)])
                subsidies += 1
            } else {
                XCTAssertEqual(reason(ev), .powerCapReached)  // 3rd subsidy rejected
            }
            s = n
            s = reduce(s, .endActions).0
            if s.phase == .runOver { break }
        }
        XCTAssertEqual(subsidies, 2)
    }

    // MARK: auto phases, bankruptcy, scoring

    func testEngine_bankruptcyShortCutNoHeatNoDojDraw() {
        var s = actionsState()
        s.debt = 500_000
        s.cash = 0
        let rng0 = s.rngState
        let (n, ev) = reduce(s, .advance)
        XCTAssertEqual(n.bankrupt, 1)
        XCTAssertEqual(n.phase, .runOver)
        XCTAssertEqual(n.dojRolls, 0)
        XCTAssertEqual(n.rngState, rng0)  // no DOJ draw
        XCTAssertEqual(n.q, 1)
        XCTAssertEqual(n.score, lostRunScore(n))
        XCTAssertLessThanOrEqual(n.score, 0)
        XCTAssertTrue(ev.contains(.runLost("bankrupt")))
        XCTAssertTrue(ev.contains(.runOver(n.score)))
        XCTAssertFalse(ev.contains { if case .dojRoll = $0 { return true } else if case .heatUpdated = $0 { return true } else { return false } })
        // the finished run accepts nothing
        for a: Action in [.advance, .chooseEvent("A"), .endFinance, .lobby(1000)] { assertRejected(n, a, .wrongPhase) }
    }

    func testEngine_indictmentEndsRunWithoutDraw() {
        var s = actionsState()
        s.heat = 200
        let (n, ev) = reduce(s, .advance)
        XCTAssertEqual(n.indicted, 1)
        XCTAssertEqual(n.phase, .runOver)
        XCTAssertEqual(n.dojRolls, 0)
        XCTAssertTrue(ev.contains(.runLost("indicted")))
        XCTAssertEqual(n.score, lostRunScore(n))
    }

    func testEngine_twelveQuartersScoreOnRunOver() {
        for cfg in [Config.default, Config.specV2] {
            var s = newGame(seed: 3, config: cfg)
            var guardN = 0
            while s.phase != .runOver && guardN < 100 {
                guardN += 1
                switch s.phase {
                case .event:
                    let (n, ev) = reduce(s, .chooseEvent("A"))
                    s = isRejected(ev) ? reduce(s, .chooseEvent("B")).0 : n
                case .finance: s = reduce(s, .endFinance).0
                case .actions: s = reduce(s, .advance).0
                default: XCTFail("stuck in \(s.phase)"); return
                }
            }
            XCTAssertEqual(s.phase, .runOver)
            XCTAssertEqual(s.score, finalScore(s))
            if s.bankrupt == 0 && s.indicted == 0 {
                XCTAssertEqual(s.q, cfg.quarters)
                XCTAssertEqual(s.score, positionScore(s))
            }
            assertRejected(s, .advance, .wrongPhase)
        }
    }

    // MARK: hostile arguments, malformed actions, state shape

    func testEngine_hostileArgumentsRejectedNeverTrap() {
        // States positioned so each verb reaches its argument checks (finance and actions phase, plenty of AP).
        let fin = financeState()
        var act = actionsState()
        act.cash = 500_000
        act.influence = 100
        act.offices[0].held = 1
        act.offices[0].loyalty = 100
        for h in hostile {
            let finance: [Action] = [.setStance(firm: h, stance: 0), .setStance(firm: 0, stance: h),
                                     .setStance(firm: h, stance: h), .setRetainer(office: h, on: true),
                                     .setRetainer(office: h, on: false), .borrow(h), .repay(h)]
            for a in finance {
                let (n, ev) = reduce(fin, a)
                XCTAssertNotNil(reason(ev), "\(a)")
                XCTAssertEqual(stateHash(n), stateHash(fin), "\(a)")
            }
            let acts: [Action] = [.lobby(h), .buySeat(firm: h), .captureOffice(h), .reinforce(h),
                                  .usePower(office: h, target: nil), .usePower(office: h, target: 1),
                                  .usePower(office: 0, target: h)]
            for a in acts {
                let (n, ev) = reduce(act, a)
                XCTAssertNotNil(reason(ev), "\(a)")
                XCTAssertEqual(stateHash(n), stateHash(act), "\(a)")
            }
            // wrong-phase positions too: every hostile verb in every phase
            for p in [Phase.event, .finance, .actions, .aiRivals, .settlement, .heatDoj, .runOver] {
                var t = act
                t.phase = p
                for a in finance + acts {
                    let (n, ev) = reduce(t, a)
                    if p != .finance && p != .actions { XCTAssertEqual(reason(ev), .wrongPhase, "\(p) \(a)") }
                    XCTAssertTrue(isRejected(ev), "\(p) \(a)")
                    XCTAssertEqual(n, t)
                }
            }
        }
        XCTAssertEqual(reduce(fin, .borrow(Int.max)).1, [.rejected(.borrowOutOfRange)])
        XCTAssertEqual(reduce(fin, .repay(Int.min)).1, [.rejected(.repayOutOfRange)])
        XCTAssertEqual(reduce(fin, .setStance(firm: Int.min, stance: 0)).1, [.rejected(.badFirm)])
        XCTAssertEqual(reduce(fin, .setRetainer(office: Int.max, on: true)).1, [.rejected(.badOffice)])
        XCTAssertEqual(reduce(act, .lobby(Int.max)).1, [.rejected(.insufficientCash)])
        XCTAssertEqual(reduce(act, .lobby(Int.min)).1, [.rejected(.lobbyTooSmall)])
        XCTAssertEqual(reduce(act, .buySeat(firm: Int.max)).1, [.rejected(.badFirm)])
        XCTAssertEqual(reduce(act, .captureOffice(Int.min)).1, [.rejected(.badOffice)])
        XCTAssertEqual(reduce(act, .usePower(office: 0, target: Int.max)).1, [.rejected(.badTarget)])
        // hostile choice strings in the event phase
        let ev0 = newGame(seed: 1, config: v2)
        for c in ["", String(repeating: "A", count: 10_000), "\u{0}", "Ａ", "A\u{0301}", "🂡"] {
            assertRejected(ev0, .chooseEvent(c), .choiceNotOffered)
        }
    }

    func testEngine_lobbyOverflowGuardOnHugeBalances() {
        // The reference uses big integers; Swift rejects a spend whose Influence product would overflow.
        var s = actionsState()
        s.cash = Int.max
        assertRejected(s, .lobby(Int.max), .amountTooLarge)
        assertRejected(s, .lobby(1 << 62), .amountTooLarge)
        s.heat = 0
        assertRejected(s, .lobby(Int.max / 2), .amountTooLarge)  // x * lobbyCoef overflows
        s.heat = 80  // hot: x * hotNum overflows first
        assertRejected(s, .lobby(Int.max / 3), .amountTooLarge)
        s.cash = 1_000_000_000_000
        s.heat = 5
        let (n, ev) = reduce(s, .lobby(1_000_000_000_000))
        XCTAssertFalse(isRejected(ev))
        XCTAssertEqual(n.cash, 0)
        XCTAssertEqual(n.influence, v2.influenceCap)  // capped
    }

    func testEngine_malformedAndUnknownActionsRejected() {
        let s = newGame(seed: 1, config: v2)
        let h = stateHash(s)
        let bad: [[JSONScalar]] = [
            [], [.null], [.int(1)], [.bool(true)], [.string("nope")], [.string("")], [.string("chooseEvent")],
            [.string("chooseEvent"), .int(1)], [.string("chooseEvent"), .null], [.string("chooseEvent"), .string("A"), .string("B")],
            [.string("advance"), .int(1)], [.string("endActions"), .null], [.string("endFinance"), .bool(false)],
            [.string("prSpin"), .int(0)], [.string("borrow")], [.string("borrow"), .bool(true)],
            [.string("borrow"), .string("1")], [.string("borrow"), .null], [.string("borrow"), .int(1), .int(2)],
            [.string("repay"), .bool(false)], [.string("lobby"), .null], [.string("buySeat")],
            [.string("buySeat"), .int(1), .int(3)], [.string("captureOffice"), .string("0")], [.string("reinforce")],
            [.string("setStance"), .int(0)], [.string("setStance"), .bool(true), .int(0)],
            [.string("setStance"), .int(0), .string("1")], [.string("setRetainer"), .int(0), .int(2)],
            [.string("setRetainer"), .int(0), .int(-1)], [.string("setRetainer"), .int(0), .string("true")],
            [.string("setRetainer"), .int(0), .null], [.string("setRetainer"), .int(0)], [.string("usePower")],
            [.string("usePower"), .int(0), .int(1), .int(2)], [.string("usePower"), .int(0), .string("x")],
            [.string("usePower"), .int(0), .bool(true)], [.string("usePower"), .bool(true)],
            [.string("Advance")], [.string("choose_event"), .string("A")],
        ]
        for a in bad {
            let (n, ev) = reduce(s, raw: a)
            XCTAssertEqual(reason(ev), .malformedAction, "\(a)")
            XCTAssertEqual(stateHash(n), h)
            XCTAssertNil(Action.parse(a), "\(a)")
        }
        // well-formed shapes parse; setRetainer takes bool or 0/1; usePower's target is optional
        XCTAssertEqual(Action.parse([.string("setRetainer"), .int(1), .int(1)]), .setRetainer(office: 1, on: true))
        XCTAssertEqual(Action.parse([.string("setRetainer"), .int(1), .int(0)]), .setRetainer(office: 1, on: false))
        XCTAssertEqual(Action.parse([.string("setRetainer"), .int(1), .bool(true)]), .setRetainer(office: 1, on: true))
        XCTAssertEqual(Action.parse([.string("usePower"), .int(2)]), .usePower(office: 2, target: nil))
        XCTAssertEqual(Action.parse([.string("usePower"), .int(2), .null]), .usePower(office: 2, target: nil))
        XCTAssertEqual(Action.parse([.string("usePower"), .int(0), .int(3)]), .usePower(office: 0, target: 3))
        // malformed is judged before the phase: a malformed verb in a legal phase and in a wrong phase agree
        var fin = s
        fin.phase = .finance
        XCTAssertEqual(reason(reduce(fin, raw: [.string("zzz")]).1), .malformedAction)
        var over = s
        over.phase = .runOver
        XCTAssertEqual(reason(reduce(over, raw: [.string("borrow"), .bool(true)]).1), .malformedAction)
    }

    func testEngine_actionScalarsRoundTripAndJSONText() {
        let all: [Action] = [.chooseEvent("A"), .setStance(firm: 0, stance: 2), .setRetainer(office: 1, on: true),
                             .borrow(5), .repay(6), .endFinance, .lobby(7), .buySeat(firm: 3), .captureOffice(2),
                             .reinforce(1), .usePower(office: 0, target: 2), .usePower(office: 2, target: nil),
                             .prSpin, .endActions, .advance]
        for a in all { XCTAssertEqual(Action.parse(a.scalars), a) }
        XCTAssertEqual(JSONScalar.string("a\"b\\c\n\u{e9}").jsonText, "\"a\\\"b\\\\c\\n\\u00e9\"")
        XCTAssertEqual(JSONScalar.bool(true).jsonText, "true")
        XCTAssertEqual(JSONScalar.null.jsonText, "null")
        XCTAssertEqual(JSONScalar.int(Int.min).jsonText, "-9223372036854775808")
        XCTAssertEqual(Action.usePower(office: 2, target: nil).scalars.map { $0.jsonText }.joined(separator: ","),
                       "\"usePower\",2,null")
    }

    func testEngine_jsonScalarDecodingKeepsBoolAndIntApart() throws {
        let line = #"["setRetainer",0,true]"#
        let a = try JSONDecoder().decode([JSONScalar].self, from: Data(line.utf8))
        XCTAssertEqual(a, [.string("setRetainer"), .int(0), .bool(true)])
        let b = try JSONDecoder().decode([JSONScalar].self, from: Data(#"["setRetainer",0,1]"#.utf8))
        XCTAssertEqual(b, [.string("setRetainer"), .int(0), .int(1)])
        let c = try JSONDecoder().decode([JSONScalar].self, from: Data(#"["usePower",0,null]"#.utf8))
        XCTAssertEqual(c, [.string("usePower"), .int(0), .null])
        let d = try JSONDecoder().decode([JSONScalar].self, from: Data(#"["borrow",12295]"#.utf8))
        XCTAssertEqual(d, [.string("borrow"), .int(12295)])
        let big = try JSONDecoder().decode([JSONScalar].self, from: Data(#"["x",-9223372036854775808,9223372036854775807]"#.utf8))
        XCTAssertEqual(big, [.string("x"), .int(Int.min), .int(Int.max)])
        XCTAssertThrowsError(try JSONDecoder().decode([JSONScalar].self, from: Data(#"["x",1.5]"#.utf8)))
        XCTAssertThrowsError(try JSONDecoder().decode([JSONScalar].self, from: Data(#"[["x"]]"#.utf8)))
        let out = try JSONEncoder().encode([JSONScalar.string("a"), .int(1), .bool(false), .null])
        XCTAssertEqual(String(decoding: out, as: UTF8.self), #"["a",1,false,null]"#)
    }

    func testEngine_floatLiteralsAreMalformedActions() {
        // Python's _is_int refuses floats even when integral; the strict parser must too.
        for text in [#"["borrow",1000.0]"#, #"["borrow",1e2]"#, #"["borrow",1E2]"#, #"["borrow",1e+2]"#,
                     #"["borrow",-0.0]"#, #"["setStance",1.0,1]"#, #"["usePower",0,2.0]"#] {
            XCTAssertNil(JSONScalar.parseList(text), text)
        }
        XCTAssertEqual(JSONScalar.parseList(#"["borrow",1000]"#), [.string("borrow"), .int(1000)])
        XCTAssertEqual(JSONScalar.parseList(#"["setRetainer",true]"#), [.string("setRetainer"), .bool(true)])
        XCTAssertEqual(JSONScalar.parseList(#" [ "setRetainer" , 0 , true ] "#),
                       [.string("setRetainer"), .int(0), .bool(true)])
        XCTAssertEqual(JSONScalar.parseList(#"["x",-9223372036854775808,9223372036854775807]"#),
                       [.string("x"), .int(Int.min), .int(Int.max)])
        XCTAssertEqual(JSONScalar.parseList(#"["usePower",2,null]"#), [.string("usePower"), .int(2), .null])
        XCTAssertEqual(JSONScalar.parseList(#"["a\u00e9\n\ud83d\ude00"]"#), [.string("a\u{e9}\n\u{1F600}")])
        XCTAssertEqual(JSONScalar.parseList("[]"), [])
        for text in ["", "[", "]", "[1,]", "[,1]", #"[["x"]]"#, #"[{"a":1}]"#, "[01]", "[-]", "[9223372036854775808]",
                     "[-9223372036854775809]", "[1] x", #"["\ud800"]"#, #"["abc]"#, "[tru]", "1"] {
            XCTAssertNil(JSONScalar.parseList(text), text)
        }
        // end to end: a float literal is rejected as malformedAction and leaves the state untouched
        let s = actionsState()
        let h0 = stateHash(s)
        for text in [#"["borrow",1000.0]"#, #"["borrow",1e2]"#, #"["borrow",1E2]"#] {
            let raw = JSONScalar.parseList(text)
            XCTAssertNil(raw)
            let (ns, ev) = reduce(s, raw: raw ?? [])
            XCTAssertEqual(ev.map { $0.tag }, ["rejected:malformedAction"])
            XCTAssertEqual(stateHash(ns), h0)
        }
        let ok = reduce(financeState(), raw: JSONScalar.parseList(#"["borrow",1000]"#) ?? [])
        XCTAssertFalse(isRejected(ok.1))
    }

    func testEngine_malformedStateRejectedNotTrapped() {
        let base = actionsState()
        var s = base
        s.firms.removeLast()
        assertRejected(s, .endActions, .malformedState)
        assertRejected(s, .advance, .malformedState)
        s = base
        s.offices.removeAll()
        assertRejected(s, .prSpin, .malformedState)
        s = base
        s.deck = [1, 2, 3]
        assertRejected(s, .advance, .malformedState)
        s = base
        s.cfg.captureCost = [25]
        assertRejected(s, .captureOffice(0), .malformedState)
        s = base
        s.cfg.baseShare = []
        assertRejected(s, .advance, .malformedState)
        // a current card outside 1...12, or a quarter past the deck
        var e = newGame(seed: 1, config: v2)
        e.deck[0] = 99
        assertRejected(e, .chooseEvent("A"), .malformedState)
        e = newGame(seed: 1, config: v2)
        e.q = 13
        assertRejected(e, .chooseEvent("A"), .malformedState)
        XCTAssertNil(currentCard(e))
    }

    func testEngine_rejectedActionsLeaveStateByteIdentical() {
        // A mid-game state and a battery of rejected actions of every kind: hash, value and canonical JSON equal.
        var s = actionsState()
        s.cash = 20_000
        s = reduce(s, .lobby(2000)).0
        let battery: [Action] = [.lobby(Int.max), .borrow(1), .setRetainer(office: 0, on: true), .endFinance,
                                 .chooseEvent("A"), .buySeat(firm: 7), .captureOffice(9), .reinforce(0),
                                 .usePower(office: 1, target: 1), .repay(5), .setStance(firm: 3, stance: 1)]
        let h = stateHash(s)
        let j = canonicalJSON(s)
        for a in battery {
            let (n, ev) = reduce(s, a)
            XCTAssertTrue(isRejected(ev), "\(a)")
            XCTAssertEqual(stateHash(n), h)
            XCTAssertEqual(canonicalJSON(n), j)
            XCTAssertEqual(n, s)
        }
    }

    func testEngine_reduceIsPureOnSuccess() {
        let s = actionsState()
        let h = stateHash(s)
        let (n, _) = reduce(s, .lobby(2000))
        XCTAssertEqual(stateHash(s), h)
        XCTAssertNotEqual(stateHash(n), h)
    }

    func testEngine_newEventTags() {
        XCTAssertEqual(Event.eventDrawn(card: 8, choice: .a).tag, "eventDrawn:8,A")
        XCTAssertEqual(Event.stanceSet(firm: 0, stance: 1).tag, "stanceSet:0,1")
        XCTAssertEqual(Event.borrowed(5).tag, "borrowed:5")
        XCTAssertEqual(Event.repaid(5).tag, "repaid:5")
        XCTAssertEqual(Event.financeEnded.tag, "financeEnded")
        XCTAssertEqual(Event.seatBought(firm: 1, seatNo: 2, price: 9).tag, "seatBought:1,2,9")
        XCTAssertEqual(Event.controlGained(2).tag, "controlGained:2")
        XCTAssertEqual(Event.rejected(.wrongPhase).tag, "rejected:wrongPhase")
        XCTAssertEqual(RejectReason.financeCapReached.rawValue, "financeCapReached")
        XCTAssertEqual(RejectReason.malformedAction.rawValue, "malformedAction")
    }

    // MARK: Python parity

    private func scalars(_ any: Any) -> [JSONScalar]? {
        guard let data = try? JSONSerialization.data(withJSONObject: any) else { return nil }
        return JSONScalar.parseList(utf8: Array(data))  // strict: float literals are malformed, as in Python
    }

    func testEngine_pythonParityVectors() throws {
        let root = try TestPaths.jsonFixture("engine_vectors.json") as! [String: [[String: Any]]]
        var accepted = 0
        var rejected = 0
        var skippedPythonRaised = 0
        var verbs: [String: Int] = [:]
        for preset in ["SPEC_V2", "DEFAULT"] {
            for (n, row) in root[preset]!.enumerated() {
                var s = StateSpec.state(row["spec"] as! [String: Any], preset)
                s.phase = Phase(rawValue: row["phase"] as! String)!
                s.q = StateSpec.int(row["q"]!)
                if (row["calibration"] as! NSNumber).boolValue { s.cfg.calibration = true }
                let h0 = stateHash(s)
                for (k, op) in (row["ops"] as! [[String: Any]]).enumerated() {
                    guard let e = op["res"] as? [String: Any] else { skippedPythonRaised += 1; continue }  // Python raised
                    let tag = "\(preset)#\(n) op\(k) \(op["a"]!) phase=\(s.phase)"
                    let (ns, ev): (GameState, [Event])
                    if let raw = scalars(op["a"]!) {
                        (ns, ev) = reduce(s, raw: raw)
                        if let first = raw.first, case .string(let v) = first, !isRejected(ev) { verbs[v, default: 0] += 1 }
                    } else {
                        // a nested (non-scalar) element cannot be a JSONScalar list: it is a malformed action
                        XCTAssertEqual(e["r"] as? String, "malformedAction", tag)
                        continue
                    }
                    if let r = e["r"] as? String {
                        rejected += 1
                        XCTAssertEqual(ev.map { $0.tag }, ["rejected:\(r)"], tag)
                        XCTAssertEqual(stateHash(ns), h0, tag)
                    } else {
                        accepted += 1
                        XCTAssertEqual(stateHash(ns), e["h"] as! String, "\(tag)\n\(canonicalJSON(ns))")
                        XCTAssertEqual(ev.map { $0.tag }, e["ev"] as! [String], tag)
                    }
                }
            }
        }
        // Vacuous-skip guard: no engine vector may be skipped (Python raised on none of them today).
        XCTAssertEqual(skippedPythonRaised, 0, "engine vectors skipped because Python raised")
        XCTAssertGreaterThan(accepted, 2000)
        XCTAssertGreaterThan(rejected, 30000)
        for v in ["chooseEvent", "setStance", "setRetainer", "borrow", "repay", "endFinance", "lobby", "buySeat",
                  "captureOffice", "reinforce", "usePower", "prSpin", "endActions", "advance"] {
            XCTAssertGreaterThan(verbs[v] ?? 0, 0, "verb \(v) never accepted in the vectors")
        }
    }

    /// Replays every cov/ random-play file (accepted and rejected attempts, as the reference played them) and
    /// compares the state hash after each attempt and the rejection reason. (S9 adds the coverage assertions.)
    func testEngine_covRandomPlaySmoke() throws {
        let dir = TestPaths.fixtures.appendingPathComponent("cov", isDirectory: true)
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".jsonl") }.sorted()
        XCTAssertEqual(files.count, 100)
        var rows = 0
        var rej = 0
        for f in files {
            let parts = f.dropLast(6).split(separator: "_")
            let cfg: Config = parts[0] == "v2" ? .specV2 : .default
            let seed = UInt64(parts[2])!
            var s = newGame(seed: seed, config: cfg)
            let text = try String(contentsOf: dir.appendingPathComponent(f), encoding: .utf8)
            for (k, line) in text.split(separator: "\n").enumerated() {
                let obj = try JSONSerialization.jsonObject(with: Data(line.utf8)) as! [String: Any]
                let raw = try XCTUnwrap(scalars(obj["action"]!))
                let (n, ev) = reduce(s, raw: raw)
                let want = obj["rejected"] as? String ?? ""
                XCTAssertEqual(reason(ev)?.rawValue ?? "", want, "\(f) line \(k + 1)")
                XCTAssertEqual(stateHash(n), obj["state_hash"] as! String, "\(f) line \(k + 1) \(raw)")
                if !want.isEmpty { rej += 1 }
                s = n
                rows += 1
            }
        }
        XCTAssertGreaterThan(rows, 10000)
        XCTAssertGreaterThan(rej, 100)
    }
}
