import XCTest
import Foundation
@testable import MVEEngine

/// S5: event deck (spec 6.9, A12-A14). Hand-pinned cases mirror tools/mve_ref/tests/test_events.py (on SPEC_V2);
/// the parity test replays events_vectors.json (every card, both choices, both presets, pinned + seeded states).
final class EventTests: XCTestCase {

    private func base(_ cfg: Config = .specV2) -> GameState {
        var s = newGame(seed: 1, config: cfg)
        s.cash = 20000
        s.debt = 10000
        s.influence = 30
        s.heat = 20
        s.firms[0].seats = 2  // controlled (C1)
        s.firms[1].seats = 1  // minority, not independent
        return s
    }

    private func run(_ card: Int, _ ch: EventChoice, _ s0: GameState? = nil) -> GameState {
        let s = s0 ?? base()
        let h = stateHash(s)
        let (n, ev) = resolveEvent(s, card: card, choice: ch)
        XCTAssertEqual(stateHash(s), h)  // purity
        XCTAssertEqual(ev, [.event(card: card, choice: ch)])
        return n
    }

    // MARK: deck and options

    func testEvent_cardTable() {
        XCTAssertEqual(eventCardNames.count, 12)
        XCTAssertEqual(eventCardNames[0], "Whistleblower Leak")
        XCTAssertEqual(eventCardNames[11], "Macro Soft Patch")
    }

    func testEvent_deckIsPermutationOfTwelveAndCurrentCard() {
        // Deck construction is newGame's shuffle12 (S1/S2); here: every card 1...12 exactly once, for many seeds,
        // and the current card of a fresh game (q == 0) is deck[0]; eventLog and deckPos stay untouched by events.
        for seed in [UInt64(0), 1, 2, 7, 200, 1 << 63, UInt64.max] {
            for cfg in [Config.default, Config.specV2] {
                var s = newGame(seed: seed, config: cfg)
                XCTAssertEqual(s.deck.sorted(), Array(1...12))
                XCTAssertEqual(s.deck[max(s.q, 1) - 1], s.deck[0])
                let card = s.deck[0]
                s.cash = 100000
                s.influence = 100
                let (n, _) = resolveEvent(s, card: card, choice: eventOptions(s, card)[0])
                XCTAssertEqual(n.deck, s.deck)
                XCTAssertEqual(n.deckPos, 0)
                XCTAssertEqual(n.eventLog, [])
                XCTAssertEqual(n.rngState, s.rngState, "resolve uses no RNG")
            }
        }
    }

    func testEvent_injectedDeck() {
        let s = newGame(seed: 1, config: .specV2, deck: [8, 1, 2, 3, 4, 5, 6, 7, 9, 10, 11, 12])
        XCTAssertEqual(s.deck[0], 8)
        XCTAssertEqual(s.deck.count, 12)
    }

    func testEvent_optionsBothWhenAffordable() {
        for card in 1...11 { XCTAssertEqual(eventOptions(base(), card), [.a, .b], "card \(card)") }
    }

    func testEvent_card12SingleOption() {
        XCTAssertEqual(eventOptions(base(), 12), [.a])
        var s = base()
        s.cash = 0
        s.influence = 0
        XCTAssertEqual(eventOptions(s, 12), [.a])
    }

    func testEvent_unaffordableAOffersOnlyB() {
        let cases: [(Int, String, Int)] = [(1, "cash", 3999), (2, "cash", 3999), (3, "cash", 4999),
                                           (5, "influence", 9), (7, "cash", 2999), (8, "cash", 2999)]
        for (card, field, val) in cases {
            var s = base()
            if field == "cash" { s.cash = val } else { s.influence = val }
            XCTAssertEqual(eventOptions(s, card), [.b], "card \(card)")
        }
    }

    func testEvent_c4UnaffordableFee() {
        var s = base()
        s.debt = 100000
        s.cash = 4999
        XCTAssertEqual(eventOptions(s, 4), [.b])
        s.cash = 5000
        XCTAssertEqual(eventOptions(s, 4), [.a, .b])
    }

    func testEvent_exactCostAffordable() {
        var s = base()
        s.cash = 4000
        XCTAssertEqual(eventOptions(s, 1), [.a, .b])
        XCTAssertEqual(run(1, .a, s).cash, 0)
        s.cash = 0
        s.influence = 10
        XCTAssertEqual(eventOptions(s, 5), [.a, .b])
        XCTAssertEqual(run(5, .a, s).influence, 0)
    }

    // MARK: cards, one test per card/option (SPEC_V2, base state)

    func testEvent_c1_A() { let n = run(1, .a); XCTAssertEqual([n.cash, n.heat], [16000, 20]) }
    func testEvent_c1_B() { let n = run(1, .b); XCTAssertEqual([n.cash, n.heat], [20000, 30]) }

    func testEvent_c2_A() {
        let n = run(2, .a)
        XCTAssertEqual([n.growthBp, n.growthTimer, n.cash], [700, 1, 16000])
        XCTAssertEqual([n.firms[0].boost, n.firms[0].boostTimer], [1000, 1])
        XCTAssertEqual(n.firms[1...].map { $0.boostTimer }, [0, 0, 0])
    }

    func testEvent_c2_B() {
        let n = run(2, .b)
        XCTAssertEqual([n.growthBp, n.cash], [700, 20000])
        XCTAssertTrue(n.firms.allSatisfy { $0.boostTimer == 0 })
    }

    func testEvent_c3_A() { let n = run(3, .a); XCTAssertEqual([n.cash, n.influence, n.heat], [15000, 42, 23]) }

    func testEvent_c3_A_influenceCap100() {
        var s = base()
        s.influence = 95
        XCTAssertEqual(run(3, .a, s).influence, 100)
        s.influence = 88
        XCTAssertEqual(run(3, .a, s).influence, 100)
        s.influence = 87
        XCTAssertEqual(run(3, .a, s).influence, 99)
    }

    func testEvent_c3_B() {
        var s = base()
        s.offices[0].held = 1
        s.offices[0].loyalty = 50
        s.offices[1].loyalty = 50  // not held
        let n = run(3, .b, s)
        XCTAssertEqual([n.offices[0].loyalty, n.offices[1].loyalty], [40, 50])
        s.offices[0].loyalty = 4
        XCTAssertEqual(run(3, .b, s).offices[0].loyalty, 0)
    }

    func testEvent_c4_A_fee() {
        let n = run(4, .a)
        XCTAssertEqual(n.cash, 20000 - bp(10000, 500))
        XCTAssertEqual(n.cash, 19500)
        XCTAssertEqual(n.ltvBp, 0)
    }

    func testEvent_c4_A_noDebtFeeZero() {
        var s = base()
        s.debt = 0
        XCTAssertEqual(run(4, .a, s).cash, 20000)
    }

    func testEvent_c4_A_feeTruncates() {
        var s = base()
        s.debt = 199  // bp(199, 500) = tdiv(99500, 10000) = 9
        XCTAssertEqual(run(4, .a, s).cash, 20000 - 9)
    }

    func testEvent_c4_B() {
        let n = run(4, .b)
        XCTAssertEqual([n.ltvBp, n.ltvTimer, n.cash], [3500, 1, 20000])
    }

    func testEvent_c5_A() { let n = run(5, .a); XCTAssertEqual([n.influence, n.heat], [20, 20]) }
    func testEvent_c5_B() { let n = run(5, .b); XCTAssertEqual([n.influence, n.heat], [30, 28]) }
    func testEvent_c6_A() { let n = run(6, .a); XCTAssertEqual([n.cash, n.heat], [26000, 28]) }
    func testEvent_c6_B() { XCTAssertEqual(run(6, .b).heat, 18) }

    func testEvent_c6_B_heatFloor() {
        var s = base()
        s.heat = 1
        XCTAssertEqual(run(6, .b, s).heat, 0)
    }

    func testEvent_c7_A_controlledExempt() {
        let n = run(7, .a)
        XCTAssertEqual(n.cash, 17000)
        XCTAssertEqual([n.firms[0].eventModTimer, n.firms[0].eventMod], [0, 0])
        for f in n.firms[1...] { XCTAssertEqual([f.eventMod, f.eventModTimer], [-300, 1]) }
    }

    func testEvent_c7_B_allFirms() {
        let n = run(7, .b)
        XCTAssertEqual(n.cash, 20000)
        XCTAssertTrue(n.firms.allSatisfy { $0.eventMod == -300 && $0.eventModTimer == 1 })
    }

    func testEvent_c7_stacksWithActiveMod() {
        var s = base()
        s.firms[2].eventMod = -200
        s.firms[2].eventModTimer = 2
        let n = run(7, .b, s)
        XCTAssertEqual([n.firms[2].eventMod, n.firms[2].eventModTimer], [-500, 2])
        s.firms[2].eventModTimer = 0  // expired: replaced, not stacked
        let m = run(7, .b, s)
        XCTAssertEqual([m.firms[2].eventMod, m.firms[2].eventModTimer], [-300, 1])
    }

    func testEvent_c8_A() { let n = run(8, .a); XCTAssertEqual([n.cash, n.heat, n.influence], [17000, 20, 30]) }
    func testEvent_c8_B() { let n = run(8, .b); XCTAssertEqual([n.heat, n.influence], [26, 25]) }

    func testEvent_c8_B_influenceFloor0() {
        var s = base()
        s.influence = 3
        XCTAssertEqual(run(8, .b, s).influence, 0)
        s.influence = 5
        XCTAssertEqual(run(8, .b, s).influence, 0)
        s.influence = 6
        XCTAssertEqual(run(8, .b, s).influence, 1)
    }

    func testEvent_c9_A() {
        let n = run(9, .a)
        XCTAssertEqual([n.firms[0].eventMod, n.firms[0].eventModTimer], [-200, 2])
        XCTAssertTrue(n.firms[1...].allSatisfy { $0.eventModTimer == 0 })
    }

    func testEvent_c9_B() {
        let n = run(9, .b)
        XCTAssertEqual(n.heat, 27)
        XCTAssertTrue(n.firms.allSatisfy { $0.eventModTimer == 0 })
    }

    func testEvent_c10_A() { let n = run(10, .a); XCTAssertEqual([n.cash, n.heat], [28000, 25]) }
    func testEvent_c10_B() { let n = run(10, .b); XCTAssertEqual([n.cash, n.heat], [20000, 20]) }

    func testEvent_c11_A() {
        let s = base()
        let n = run(11, .a, s)
        // independents are firms 2 and 3 (seats 0); equal base shares 3000: the lowest index wins
        XCTAssertEqual([n.firms[2].boost, n.firms[2].boostTimer], [-2000, 1])
        XCTAssertEqual([n.firms[3].boost, n.firms[3].boostTimer], [0, 0])
        XCTAssertEqual([n.firms[0].boost, n.firms[0].boostTimer], [1000, 1])
        XCTAssertEqual(n.heat, 24)
    }

    func testEvent_c11_B_forcedOnly() {
        let n = run(11, .b)
        XCTAssertEqual(n.firms.map { $0.boost }.sorted(), [-2000, 0, 0, 0])
        XCTAssertEqual([n.heat, n.firms[0].boostTimer], [20, 0])
    }

    func testEvent_c11_oneSeatFirmIsIndependent() {
        var s = base()
        s.firms[1].share = 1000
        s.firms[2].share = 2000
        s.firms[3].share = 2000
        s.firms[2].seats = 1  // minority seat in C3: still independent (spec 6.4)
        let n = run(11, .b, s)
        XCTAssertEqual([n.firms[2].boost, n.firms[3].boost], [-2000, 0])
    }

    func testEvent_c11_tieLowestIndexAndStrictlyGreaterWins() {
        var s = base()
        s.firms[1].share = 1000
        s.firms[2].share = 2000
        s.firms[3].share = 2000
        XCTAssertEqual(run(11, .b, s).firms.map { $0.boost }, [0, 0, -2000, 0])
        s.firms[3].share = 2001
        XCTAssertEqual(run(11, .b, s).firms.map { $0.boost }, [0, 0, 0, -2000])
    }

    func testEvent_c11_noIndependentFirm() {
        var s = base()
        s.firms[1].seats = 2
        s.firms[2].seats = 2
        s.firms[3].seats = 2
        let n = run(11, .a, s)
        XCTAssertTrue(n.firms.allSatisfy { $0.boost == 1000 })
        XCTAssertEqual(n.heat, 24)
        let b = run(11, .b, s)  // no target, no controlled boost
        XCTAssertTrue(b.firms.allSatisfy { $0.boost == 0 && $0.boostTimer == 0 })
        XCTAssertEqual(b.heat, 20)
    }

    func testEvent_c11_boostStacksOnlyWhileTimerActive() {
        var s = base()
        s.firms[0].boost = 500
        s.firms[0].boostTimer = 1
        XCTAssertEqual(run(11, .a, s).firms[0].boost, 1500)
        s.firms[0].boostTimer = 0
        XCTAssertEqual(run(11, .a, s).firms[0].boost, 1000)
    }

    func testEvent_c12_forced() {
        var s = base()
        s.growthBp = 200
        for ch in [EventChoice.a, EventChoice.b] {
            let (n, ev) = resolveEvent(s, card: 12, choice: ch)
            XCTAssertEqual([n.growthBp, n.growthTimer], [0, 1])
            XCTAssertEqual(ev, [.event(card: 12, choice: .a)], "card 12 maps any choice to A")
        }
    }

    func testEvent_defaultPresetSameCardEffects() {
        // Cards do not read preset tunables except the cost of card 4 (debt) which is preset-independent.
        for card in 1...12 {
            let a = resolveEvent(base(.specV2), card: card, choice: eventOptions(base(.specV2), card)[0]).0
            let b = resolveEvent(base(.default), card: card, choice: eventOptions(base(.default), card)[0]).0
            XCTAssertEqual(a.cash, b.cash)
            XCTAssertEqual(a.heat, b.heat)
            XCTAssertEqual(a.influence, b.influence)
        }
    }

    func testEvent_tags() {
        XCTAssertEqual(Event.event(card: 3, choice: .b).tag, "event:3,B")
        XCTAssertEqual(Event.dojRoll(p: 4000, roll: 3999, hit: true).tag, "dojRoll:4000,3999,true")
        XCTAssertEqual(Event.settle(.marginCallSold(firm: 1, seatNo: 2, proceeds: 7)).tag, "sold:1,2,7")
    }

    // MARK: Python parity

    func testEvent_pythonParityVectors() throws {
        let root = try TestPaths.jsonFixture("events_vectors.json") as! [String: [[String: Any]]]
        var resolved = 0
        var onlyB = 0
        var notOffered = 0
        for preset in ["SPEC_V2", "DEFAULT"] {
            for (n, row) in root[preset]!.enumerated() {
                let s = StateSpec.state(row["spec"] as! [String: Any], preset)
                for c in row["cards"] as! [[String: Any]] {
                    let card = StateSpec.int(c["card"]!)
                    let tag = "\(preset)#\(n) card \(card)"
                    let opts = eventOptions(s, card)
                    XCTAssertEqual(opts.map { $0.rawValue }, c["opts"] as! [String], tag)
                    if opts == [.b] { onlyB += 1 }
                    let res = c["res"] as! [String: [String: Any]]
                    for ch in [EventChoice.a, EventChoice.b] {
                        let e = res[ch.rawValue]!
                        if e["err"] != nil {
                            // Python raised: the choice is not offered (card 12 never errors)
                            XCTAssertFalse(opts.contains(ch), "\(tag) \(ch)")
                            notOffered += 1
                            continue
                        }
                        XCTAssertTrue(card == 12 || opts.contains(ch), "\(tag) \(ch)")
                        let (ns, ev) = resolveEvent(s, card: card, choice: ch)
                        XCTAssertEqual(stateHash(ns), e["h"] as! String, "\(tag) \(ch)")
                        XCTAssertEqual(ev.map { $0.tag }, e["ev"] as! [String], "\(tag) \(ch)")
                        resolved += 1
                    }
                }
            }
        }
        // Vacuous-skip guard: choices Python refused (err) are not resolved, but each is asserted absent from
        // eventOptions above. 366 today; any change means the vectors or the option rules moved.
        XCTAssertEqual(notOffered, 366, "event choices where Python raised")
        XCTAssertGreaterThan(resolved, 8000)
        XCTAssertGreaterThan(onlyB, 100, "vectors must exercise unaffordable A")
    }
}
