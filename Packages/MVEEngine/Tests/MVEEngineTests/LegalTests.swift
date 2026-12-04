import XCTest
import Foundation
@testable import MVEEngine

/// V2: legal-actions API and event previews (plan docs/plutocracy-save-and-shell-plan.md §6 V2).
final class LegalTests: XCTestCase {

    // MARK: - state corpus

    /// Visits the start state and every state after an ACCEPTED row of the file.
    private static func visitStates(_ f: CoverageParityTests.CovFile, _ body: (GameState) -> Void) {
        guard let text = try? String(contentsOf: f.url, encoding: .utf8) else { return }
        var s = newGame(seed: f.seed, config: f.config)
        body(s)
        for line in text.split(separator: "\n") {
            guard let raw = GoldenParityTests.actionField(Data(line.utf8)) else { continue }
            let (n, ev) = reduce(s, raw: raw)
            if case .rejected? = ev.first { continue }
            s = n
            body(s)
        }
    }

    private static func corpusFiles() throws -> [CoverageParityTests.CovFile] {
        let cov = try CoverageParityTests.files("cov")
        let covx = try CoverageParityTests.files("covx")
        var out = cov
        var i = 0
        while i < covx.count { out.append(covx[i]); i += 10 }
        return out
    }

    private final class Sink: @unchecked Sendable {
        private let lock = NSLock()
        private(set) var failures: [String] = []
        private(set) var states = 0
        private(set) var checks = 0
        func add(_ f: [String], states n: Int, checks c: Int) {
            lock.lock(); defer { lock.unlock() }
            failures.append(contentsOf: f.prefix(5)); states += n; checks += c
        }
    }

    private func forEachFile(_ perFile: @escaping @Sendable (CoverageParityTests.CovFile) -> (failures: [String], states: Int, checks: Int)) throws -> Sink {
        let files = try Self.corpusFiles()
        let sink = Sink()
        DispatchQueue.concurrentPerform(iterations: files.count) { i in
            let r = perFile(files[i])
            sink.add(r.failures, states: r.states, checks: r.checks)
        }
        return sink
    }

    // MARK: - candidate list (plan V2 (a))

    static func candidates(_ s: GameState) -> [Action] {
        var c: [Action] = [.chooseEvent("A"), .chooseEvent("B"), .chooseEvent("C")]
        for f in 0..<4 { for st in 0..<3 { c.append(.setStance(firm: f, stance: st)) } }
        c.append(.setStance(firm: 4, stance: 0)); c.append(.setStance(firm: -1, stance: 0))
        for o in 0..<3 { c.append(.setRetainer(office: o, on: true)); c.append(.setRetainer(office: o, on: false)) }
        c.append(.setRetainer(office: 3, on: true))
        let room = max(0, dMax(s) - s.debt)
        for k in [0, 1, room, room + 1] { c.append(.borrow(k)) }
        let rh = min(s.cash, s.debt)
        for k in [0, 1, rh, rh + 1] { c.append(.repay(k)) }
        let lo = s.cfg.lobbyMin
        for k in [lo - 1, lo, s.cash, s.cash + 1] { c.append(.lobby(k)) }
        for f in 0...4 { c.append(.buySeat(firm: f)) }
        for o in 0...3 { c.append(.captureOffice(o)); c.append(.reinforce(o)) }
        for t in [nil, -1, 0, 1, 2, 3, 4] as [Int?] { c.append(.usePower(office: 0, target: t)) }
        c.append(.usePower(office: 1, target: nil)); c.append(.usePower(office: 2, target: nil))
        c.append(.prSpin); c.append(.endFinance); c.append(.endActions); c.append(.advance)
        return c
    }

    private static func verdict(_ s: GameState, _ a: Action) -> Availability {
        let (n, ev) = reduce(s, a)
        if case .rejected(let r)? = ev.first {
            if n != s { return .unavailable(.malformedState) }  // a rejection must leave the state unchanged
            return .unavailable(r)
        }
        return .available
    }

    /// Concrete (action, availability) pairs of the current-phase menu, ranged verbs at their ends.
    private static func menuEntries(_ l: LegalActions, _ s: GameState) -> [(Action, Availability)] {
        var out: [(Action, Availability)] = []
        if let e = l.event {
            for o in e.options { out.append((.chooseEvent(o.choice), o.availability)) }
        }
        if let f = l.finance {
            for o in f.stances { out.append((.setStance(firm: o.firm, stance: o.stance), o.availability)) }
            for o in f.retainers { out.append((.setRetainer(office: o.office, on: !o.isOn), o.availability)) }
            out.append((.endFinance, f.endFinance))
        }
        if let m = l.actions {
            for o in m.seats { out.append((.buySeat(firm: o.firm), o.availability)) }
            for o in m.captures { out.append((.captureOffice(o.office), o.availability)) }
            for o in m.reinforce { out.append((.reinforce(o.office), o.availability)) }
            for o in m.auditTargets { out.append((.usePower(office: 0, target: o.firm), o.availability)) }
            out.append((.usePower(office: 1, target: nil), m.quash.availability))
            out.append((.usePower(office: 2, target: nil), m.subsidy.availability))
            out.append((.prSpin, m.prSpin.availability))
            out.append((.advance, m.advance))
            out.append((.endActions, m.advance))
        }
        return out
    }

    private static func checkState(_ s: GameState, _ tag: String, _ fail: inout [String]) -> Int {
        var checks = 0
        func bad(_ m: String) { fail.append("\(tag) phase \(s.phase) q\(s.q): \(m)") }
        let l = legalActions(s)
        if l.phase != s.phase { bad("menu phase") }
        // only the current phase's menu is present
        if (l.event != nil) != (s.phase == .event) || (l.finance != nil) != (s.phase == .finance)
            || (l.actions != nil) != (s.phase == .actions) { bad("menu presence") }
        // availability == reduce verdict, for the full candidate list
        for a in candidates(s) {
            checks += 1
            let want = verdict(s, a)
            if availability(s, a) != want { bad("availability \(a) \(availability(s, a)) vs \(want)") }
        }
        // every menu entry equals availability of its concrete action
        for (a, av) in menuEntries(l, s) {
            checks += 1
            if av != availability(s, a) { bad("menu entry \(a): \(av) vs \(availability(s, a))") }
        }
        // exhaustive: an accepted non-ranged candidate shows up as an available menu entry
        let entries = menuEntries(l, s)
        for a in candidates(s) {
            switch a {
            case .borrow, .repay, .lobby: continue
            case .chooseEvent(let c) where c == "C": continue
            case .setRetainer(let o, let on) where o >= 0 && o < 3 && on == (s.offices[o].retainerOn != 0): continue  // menu offers the toggle
            default: break
            }
            if verdict(s, a) == .available {
                checks += 1
                if !entries.contains(where: { $0.0 == a && $0.1 == .available }) { bad("accepted \(a) missing from menu") }
            }
        }
        // ranged verbs
        func rangedCheck(_ name: String, _ r: RangedOption?, lo: Int, hi: Int, _ make: (Int) -> Action) {
            guard let r = r else { return }
            checks += 1
            if r.availability != availability(s, make(lo)) { bad("\(name) availability vs lo") }
            if let range = r.range {
                if !r.availability.isAvailable { bad("\(name) range with unavailable") }
                for k in [range.lowerBound, range.upperBound] where !verdict(s, make(k)).isAvailable { bad("\(name) end \(k) rejected") }
                for k in [range.lowerBound - 1, range.upperBound + 1] where verdict(s, make(k)).isAvailable { bad("\(name) outside \(k) accepted") }
                if range.lowerBound != lo { bad("\(name) lo") }
                if range.upperBound != hi { bad("\(name) hi") }
            } else {
                if r.availability.isAvailable { bad("\(name) nil range but available") }
                if lo <= hi && verdict(s, make(lo)).isAvailable { bad("\(name) nil range but lo accepted") }
            }
        }
        rangedCheck("borrow", l.finance?.borrow, lo: 1, hi: max(0, dMax(s) - s.debt)) { .borrow($0) }
        rangedCheck("repay", l.finance?.repay, lo: 1, hi: min(s.cash, s.debt)) { .repay($0) }
        rangedCheck("lobby", l.actions?.lobby, lo: s.cfg.lobbyMin, hi: s.cash) { .lobby($0) }
        // Regulator audit: available iff some target is accepted
        if let m = l.actions {
            checks += 1
            let any = (0..<4).contains { verdict(s, .usePower(office: 0, target: $0)).isAvailable }
            if m.audit.availability.isAvailable != any { bad("audit availability") }
        }
        return checks
    }

    // (a) equivalence over cov/ (all) and covx/ (every 10th)
    func testEquivalenceAgainstReduceOverCorpus() throws {
        let sink = try forEachFile { f in
            var fail: [String] = []
            var states = 0
            var checks = 0
            Self.visitStates(f) { s in
                states += 1
                checks += Self.checkState(s, f.name, &fail)
            }
            return (fail, states, checks)
        }
        XCTAssertEqual(sink.failures, [])
        XCTAssertGreaterThan(sink.states, 10_000)
        print("LegalTests equivalence: \(sink.states) states, \(sink.checks) checks")
    }

    // (b) seat prices equal seatPrice and the cash reduce actually charges
    func testSeatPricesMatchSeatPriceAndCashCharged() throws {
        let sink = try forEachFile { f in
            var fail: [String] = []
            var states = 0
            var bought = 0
            Self.visitStates(f) { s in
                guard let m = legalActions(s).actions else { return }
                states += 1
                for o in m.seats {
                    let fm = s.firms[o.firm]
                    if fm.seats >= 3 {
                        if o.price != nil || o.seatNo != nil { fail.append("\(f.name) firm \(o.firm): seat info with all seats held") }
                        continue
                    }
                    let n = fm.seats + 1
                    let want = seatPrice(max(fm.v, fm.fund), n, s.heat, fm.auditTimer > 0, s.cfg)
                    if o.seatNo != n || o.price != want { fail.append("\(f.name) firm \(o.firm): price \(String(describing: o.price)) want \(want)") }
                    if o.influenceCost != (n == 3 ? s.cfg.seat3Influence : 0) { fail.append("\(f.name) influenceCost") }
                    guard o.availability.isAvailable else { continue }
                    bought += 1
                    let (post, ev) = reduce(s, .buySeat(firm: o.firm))
                    if s.cash - post.cash != o.price { fail.append("\(f.name) firm \(o.firm): charged \(s.cash - post.cash) listed \(String(describing: o.price))") }
                    if !ev.contains(.seatBought(firm: o.firm, seatNo: n, price: want)) { fail.append("\(f.name) seatBought event") }
                    if s.influence - post.influence != o.influenceCost { fail.append("\(f.name) influence charged") }
                    if post.heat - s.heat != (o.controlHeat ?? 0) { fail.append("\(f.name) control heat") }
                }
            }
            return (fail, states, bought)
        }
        XCTAssertEqual(sink.failures, [])
        XCTAssertGreaterThan(sink.checks, 500, "too few seat purchases were exercised")
    }

    // Prices of the other listed costs/gains equal what reduce changes.
    func testPowerPrReinforceFiguresMatchReduce() throws {
        let sink = try forEachFile { f in
            var fail: [String] = []
            var checks = 0
            Self.visitStates(f) { s in
                guard let m = legalActions(s).actions else { return }
                for o in m.reinforce where o.availability.isAvailable {
                    let (post, _) = reduce(s, .reinforce(o.office)); checks += 1
                    if s.cash - post.cash != o.cost || post.offices[o.office].loyalty - s.offices[o.office].loyalty != o.gain { fail.append("\(f.name) reinforce") }
                }
                if m.prSpin.availability.isAvailable {
                    let (post, _) = reduce(s, .prSpin); checks += 1
                    if s.cash - post.cash != m.prSpin.cost || post.heat - s.heat != m.prSpin.heatDelta { fail.append("\(f.name) prSpin") }
                }
                if m.quash.availability.isAvailable {
                    let (post, _) = reduce(s, .usePower(office: 1, target: nil)); checks += 1
                    if s.cash - post.cash != m.quash.cashCost || post.heat - s.heat != m.quash.heatDelta { fail.append("\(f.name) quash") }
                }
                if m.audit.availability.isAvailable, let t = m.auditTargets.first(where: { $0.availability.isAvailable }) {
                    let (post, _) = reduce(s, .usePower(office: 0, target: t.firm)); checks += 1
                    if m.audit.heatDelta != post.heat - s.heat { fail.append("\(f.name) audit") }
                }
                if m.subsidy.availability.isAvailable {
                    let (post, _) = reduce(s, .usePower(office: 2, target: nil)); checks += 1
                    if post.cash - s.cash != m.subsidy.cashGain || post.heat - s.heat != m.subsidy.heatDelta { fail.append("\(f.name) subsidy") }
                }
                if m.lobby.range != nil {
                    let x = s.cfg.lobbyMin
                    let (post, _) = reduce(s, .lobby(x)); checks += 1
                    let want = min(s.cfg.influenceCap, s.influence + lobbyDI(x, s.heat, s.cfg))
                    if post.influence != want || s.cash - post.cash != x { fail.append("\(f.name) lobby") }
                }
            }
            return (fail, 0, checks)
        }
        XCTAssertEqual(sink.failures, [])
        XCTAssertGreaterThan(sink.checks, 1000)
    }

    // (c) event OptionDelta equals the state diff after reduce(chooseEvent)
    func testEventOptionDeltaEqualsStateDiff() throws {
        let sink = try forEachFile { f in
            var fail: [String] = []
            var checks = 0
            Self.visitStates(f) { s in
                guard s.phase == .event, let menu = legalActions(s).event else { return }
                if menu.card != currentCard({ var t = s; if t.q == 0 { t.q = 1 }; return t }()) { fail.append("\(f.name) card") }
                if menu.name != eventCardNames[menu.card - 1] { fail.append("\(f.name) name") }
                for o in menu.options {
                    checks += 1
                    let (post, _) = reduce(s, .chooseEvent(o.choice))
                    guard o.availability.isAvailable else {
                        if o.delta != nil { fail.append("\(f.name) delta on unavailable option") }
                        if post != s { fail.append("\(f.name) rejected option changed state") }
                        continue
                    }
                    guard let d = o.delta else { fail.append("\(f.name) missing delta"); continue }
                    var loy = 0
                    for i in 0..<3 { loy += post.offices[i].loyalty - s.offices[i].loyalty }
                    var mods: [FirmTimedMod] = []
                    for i in 0..<4 {
                        let a = s.firms[i], b = post.firms[i]
                        if a.boost != b.boost || a.boostTimer != b.boostTimer || a.eventMod != b.eventMod || a.eventModTimer != b.eventModTimer {
                            mods.append(FirmTimedMod(firm: i, boost: b.boost, boostTimer: b.boostTimer, eventMod: b.eventMod, eventModTimer: b.eventModTimer))
                        }
                    }
                    let want = OptionDelta(cash: post.cash - s.cash, influence: post.influence - s.influence,
                                           heat: post.heat - s.heat, loyaltyTotal: loy,
                                           growthBp: post.growthBp != s.growthBp ? post.growthBp : nil,
                                           ltvBp: post.ltvBp != s.ltvBp ? post.ltvBp : nil, firmMods: mods)
                    if d != want { fail.append("\(f.name) q\(s.q) card \(menu.card) \(o.choice): \(d) vs \(want)") }
                    // the cost listed for the option is what is charged (option A, non-calibration)
                    if o.choice == "A" && !s.cfg.calibration {
                        let c = eventCost(s, menu.card)
                        if o.cashCost != c.cash || o.influenceCost != c.influence { fail.append("\(f.name) cost") }
                    }
                }
            }
            return (fail, 0, checks)
        }
        XCTAssertEqual(sink.failures, [])
        XCTAssertGreaterThan(sink.checks, 100)
    }

    /// Every card, both options, from a hand-built rich state (offices held, so card 3B moves Loyalty).
    func testEventDeltaAllCardsBothChoices() {
        var seen = 0
        for card in 1...12 {
            var s = newGame(seed: 5, config: .default, deck: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12])
            s.deck[0] = card
            s.cash = 100_000; s.influence = 50; s.debt = 20_000; s.heat = 20
            for o in 0..<3 { s.offices[o].held = 1; s.offices[o].loyalty = 60 }
            s.firms[0].seats = 2
            guard let m = legalActions(s).event else { return XCTFail("no menu card \(card)") }
            XCTAssertEqual(m.card, card)
            for o in m.options {
                guard let d = o.delta else { XCTFail("card \(card) \(o.choice) unavailable"); continue }
                let (post, _) = reduce(s, .chooseEvent(o.choice))
                XCTAssertEqual(d.cash, post.cash - s.cash, "card \(card)")
                XCTAssertEqual(d.heat, post.heat - s.heat, "card \(card)")
                XCTAssertEqual(d.influence, post.influence - s.influence, "card \(card)")
                seen += 1
            }
        }
        XCTAssertEqual(seen, 23)  // 11 cards x 2 + card 12 x 1
    }

    // (d) no menu exposes the deck: structure, and independence from every future card and the RNG
    func testNoDeckExposure() throws {
        // 1. No reflected label or type name mentions the deck, RNG or seed.
        let banned = ["deck", "rng", "seed", "future", "next", "roll"]
        func walk(_ v: Any, _ path: String, _ bad: inout [String]) {
            let m = Mirror(reflecting: v)
            for name in [String(describing: type(of: v)).lowercased(), path.lowercased()] {
                for b in banned where name.contains(b) { bad.append("\(path): \(name)") }
            }
            for c in m.children { walk(c.value, path + "." + (c.label ?? "_"), &bad) }
        }
        var rich = newGame(seed: 11)
        rich.phase = .actions
        rich.q = 4
        var bad: [String] = []
        let s0 = newGame(seed: 11)
        for st in [s0, { var t = s0; t.phase = .finance; return t }(), rich] { walk(legalActions(st), "legal", &bad) }
        XCTAssertEqual(bad, [])

        // 2. The output depends on the current card but on no other deck slot and on no RNG state.
        let files = try Self.corpusFiles()
        var compared = 0
        var i = 0
        while i < files.count {
            var n = 0
            Self.visitStates(files[i]) { s in
                n += 1
                if n % 7 != 0 { return }
                let cur = max(s.q, 1) - 1
                var t = s
                var k = cur + 1
                while k < 12 { t.deck[k] = (t.deck[k] + 5) % 12 + 1; k += 1 }   // a different future
                t.rngState = s.rngState &+ 12345
                t.seed = s.seed &+ 1
                XCTAssertEqual(legalActions(s), legalActions(t), "\(files[i].name) q\(s.q) depends on hidden data")
                compared += 1
            }
            i += 9
        }
        XCTAssertGreaterThan(compared, 200)
    }

    // (e) 1,000 calls on a mid-game state
    func testThousandCallsUnderFiveSeconds() throws {
        let f = try CoverageParityTests.files("cov")[3]
        var mid: GameState? = nil
        Self.visitStates(f) { s in
            if mid == nil && s.phase == .actions && s.q >= 6 && s.cash > 0 { mid = s }
        }
        let s = try XCTUnwrap(mid)
        var sink = 0
        let clock = ContinuousClock()
        let d = clock.measure {
            for _ in 0..<1000 { sink &+= legalActions(s).actions?.ap ?? 0 }
        }
        let secs = Double(d.components.seconds) + Double(d.components.attoseconds) * 1e-18
        print("LegalTests timing: 1000 legalActions calls (q\(s.q), actions phase) in \(secs) s")
        XCTAssertGreaterThan(sink, -1)
        XCTAssertLessThan(secs, 5.0)
    }

    // GameSession.legal convenience
    func testSessionLegalMatchesState() {
        var session = GameSession(seed: 7)
        XCTAssertEqual(session.legal, legalActions(session.state))
        XCTAssertNotNil(session.legal.event)
        _ = session.apply(.chooseEvent("B"))
        XCTAssertNotNil(session.legal.finance)
        XCTAssertNil(session.legal.event)
        _ = session.apply(.endFinance)
        XCTAssertNotNil(session.legal.actions)
    }
}
