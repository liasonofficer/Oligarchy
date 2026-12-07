import Foundation
import MVEEngine
import XCTest
@testable import PlutocracyCore

/// V6 presenter tests (plan section 6). Everything is built from public engine values only.
final class PresenterTests: XCTestCase {
    // MARK: helpers

    private var repoRoot: URL { Fixtures.packages.deletingLastPathComponent() }
    private var covDir: URL { Fixtures.packages.appendingPathComponent("MVEEngine/Fixtures/cov") }

    private func accepted(_ dir: URL, _ name: String) throws -> (seed: UInt64, actions: [Action]) {
        struct Row: Decodable { let action: [JSONScalar]; let rejected: String }
        let parts = name.replacingOccurrences(of: ".jsonl", with: "").split(separator: "_")
        let seed = try XCTUnwrap(UInt64(parts[2]))
        let text = try String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        var out: [Action] = []
        for line in text.split(separator: "\n") {
            let row = try JSONDecoder().decode(Row.self, from: Data(line.utf8))
            if row.rejected.isEmpty { out.append(try XCTUnwrap(Action.parse(row.action))) }
        }
        return (seed, out)
    }

    private func names(_ dir: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).filter { $0.hasSuffix(".jsonl") }.sorted()
    }

    // MARK: Fmt

    func testMoneyTable() {
        let table: [(Int, String)] = [
            (0, "$0.00M"), (4, "$0.00M"), (5, "$0.01M"), (10, "$0.01M"), (999, "$1.00M"), (1500, "$1.50M"),
            (12344, "$12.34M"), (12345, "$12.35M"), (20000, "$20.00M"), (162540, "$162.54M"),
            (1_000_000, "$1,000.00M"), (1_234_567, "$1,234.57M"),
            (-4, "$0.00M"), (-5, "-$0.01M"), (-1500, "-$1.50M"), (-2890, "-$2.89M"), (-1_234_567, "-$1,234.57M"),
        ]
        for (k, want) in table { XCTAssertEqual(Fmt.money(k), want, "money(\(k))") }
    }

    func testSignedMoneyIntAndSpoken() {
        XCTAssertEqual(Fmt.signedMoney(0), "+$0.00M")
        XCTAssertEqual(Fmt.signedMoney(1500), "+$1.50M")
        XCTAssertEqual(Fmt.signedMoney(-2240), "-$2.24M")
        XCTAssertEqual(Fmt.int(0), "0")
        XCTAssertEqual(Fmt.int(999), "999")
        XCTAssertEqual(Fmt.int(1000), "1,000")
        XCTAssertEqual(Fmt.int(-1_234_567), "-1,234,567")
        XCTAssertEqual(Fmt.signedInt(12), "+12")
        XCTAssertEqual(Fmt.signedInt(-12), "-12")
        XCTAssertEqual(Fmt.spokenMoney(20000), "20.00 million dollars")
        XCTAssertEqual(Fmt.spokenMoney(-1500), "minus 1.50 million dollars")
    }

    func testPctTable() {
        let table: [(Int, String)] = [
            (0, "0.00%"), (5, "0.05%"), (100, "1.00%"), (2393, "23.93%"), (10000, "100.00%"),
            (-5, "-0.05%"), (-2393, "-23.93%"), (-10000, "-100.00%"),
        ]
        for (bp, want) in table { XCTAssertEqual(Fmt.pct(bp), want, "pct(\(bp))") }
        XCTAssertEqual(Fmt.pct(2393), "23.93%")
    }

    func testDate() {
        XCTAssertEqual(Fmt.date(unixSeconds: 0), "1970-01-01")
        XCTAssertEqual(Fmt.date(unixSeconds: 951_782_400), "2000-02-29")
        XCTAssertEqual(Fmt.date(unixSeconds: 1_700_000_000), "2023-11-14")
        XCTAssertEqual(Fmt.date(unixSeconds: -1), "1969-12-31")
    }

    // MARK: Reason texts

    func testEveryRejectReasonHasText() {
        XCTAssertEqual(RejectReason.allCases.count, 26)
        for r in RejectReason.allCases {
            XCTAssertFalse(ReasonText.text(r).isEmpty, "\(r)")
            XCTAssertTrue(ReasonText.withCode(r).hasPrefix(r.rawValue))
        }
        XCTAssertFalse(ReasonText.text(.malformedState).isEmpty)
        XCTAssertFalse(ReasonText.text(.amountTooLarge).isEmpty)
        // Ported verbatim from play.py REASONS.
        XCTAssertEqual(ReasonText.text(.insufficientCash), "not enough cash")
        XCTAssertEqual(ReasonText.text(.borrowOutOfRange), "amount is outside your credit room (D_max minus debt)")
        XCTAssertEqual(ReasonText.withCode(.divestLock), "divestLock (divestiture lock: cannot buy seats here yet)")
    }

    func testReasonTextsMatchPlayPy() throws {
        let src = try String(contentsOf: repoRoot.appendingPathComponent("tools/mve_ref/play.py"), encoding: .utf8)
        let re = try NSRegularExpression(pattern: "^    \"(\\w+)\": \"(.*)\",$", options: [.anchorsMatchLines])
        var found = 0
        for m in re.matches(in: src, range: NSRange(src.startIndex..., in: src)) {
            let code = String(src[Range(m.range(at: 1), in: src)!])
            let text = String(src[Range(m.range(at: 2), in: src)!])
            guard let r = RejectReason(rawValue: code) else { continue }
            XCTAssertEqual(ReasonText.text(r), text, code)
            found += 1
        }
        XCTAssertEqual(found, 24)
    }

    // MARK: Yardsticks

    func testYardsticksEqualReport() throws {
        let url = repoRoot.appendingPathComponent("tools/mve_ref/reports/r16-defaults/report.json")
        let obj = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any]
        let stats = try XCTUnwrap(obj?["stats"] as? [String: Any])
        func median(_ bot: String) throws -> Int {
            let d = try XCTUnwrap(stats[bot] as? [String: Any])
            return try XCTUnwrap(d["median"] as? Int)
        }
        XCTAssertEqual(Yardsticks.conservative, try median("conservative"))
        XCTAssertEqual(Yardsticks.politicalV3, try median("political_v3"))
        XCTAssertEqual(Yardsticks.aggressiveV5, try median("aggressive_v5"))
        XCTAssertEqual(Yardsticks.all.map(\.median), [95027, 162540, 156765])
        XCTAssertEqual(Yardsticks.note, "yardsticks, not targets")
        XCTAssertTrue(Yardsticks.comparisonLine(score: 100_000).contains("yardsticks, not targets"))
        XCTAssertEqual(
            Yardsticks.comparisonLine(score: 100_000),
            "Role-bot medians (1000 seeds, yardsticks, not targets): Conservative $95.03M, Political $162.54M, "
                + "Aggressive $156.77M. Your score $100.00M is above Conservative, below Political, below Aggressive.")
    }

    // MARK: Menus vs the engine

    /// States from 50 cov/ games at several cut points, covering all three interactive phases.
    private func sampleStates() throws -> [GameState] {
        var out: [GameState] = []
        for name in names(covDir).prefix(50) {
            let g = try accepted(covDir, name)
            var s = GameSession(seed: g.seed)
            let cuts: Set<Int> = [0, g.actions.count / 5, g.actions.count / 2, (g.actions.count * 4) / 5]
            for (i, a) in g.actions.enumerated() {
                if cuts.contains(i) { out.append(s.state) }
                let (n, r) = s.applying(a)
                if case .accepted = r { s = n }
            }
        }
        return out
    }

    private func checkRow(_ s: GameState, _ row: MenuRow, file: StaticString = #filePath, line: UInt = #line) {
        if let a = row.action {
            switch availability(s, a) {
            case .available:
                XCTAssertTrue(row.isAvailable, row.id, file: file, line: line)
                XCTAssertNil(row.reasonText, file: file, line: line)
            case .unavailable(let r):
                XCTAssertFalse(row.isAvailable, row.id, file: file, line: line)
                XCTAssertEqual(row.reason, r, row.id, file: file, line: line)
                XCTAssertEqual(row.reasonText, ReasonText.text(r), file: file, line: line)
            }
        }
        XCTAssertEqual(row.isGreyed, !row.isAvailable, file: file, line: line)
        if row.isGreyed { XCTAssertFalse((row.reasonText ?? "").isEmpty, row.id, file: file, line: line) }
    }

    func testGreyedRowsMatchLegalActionsOn50CovStates() throws {
        let states = try sampleStates()
        XCTAssertGreaterThanOrEqual(states.count, 150)
        var seen: Set<Phase> = []
        var greyed = 0, rows = 0, agHeld = 0
        for s in states {
            let legal = legalActions(s)
            seen.insert(s.phase)
            let dash = DashboardModel(s)
            XCTAssertEqual(dash.agShiftNote != nil, s.offices[1].held != 0)
            if s.offices[1].held != 0 { agHeld += 1 }
            XCTAssertEqual(dash.dojBp, dojP(s.heat, s.offices[1].held != 0, s.cfg))
            if let ev = EventCardModel(legal) {
                let menu = try XCTUnwrap(legal.event)
                for o in menu.options {
                    let m = try XCTUnwrap(ev.options.first { $0.choice == o.choice })
                    XCTAssertEqual(m.isAvailable, o.availability.isAvailable)
                    if case .unavailable(let r) = o.availability { XCTAssertEqual(m.reason, r) }
                    XCTAssertEqual(m.isAvailable, availability(s, m.action).isAvailable)
                    XCTAssertEqual(m.reasonText == nil, m.isAvailable)
                }
                if menu.card == 12 {
                    XCTAssertEqual(ev.options.map(\.choice), ["A", "B"])
                    XCTAssertEqual(ev.options[1].reasonText, "this card has no choice")
                }
                rows += ev.options.count
            }
            if let fin = FinanceMenuModel(legal, state: s) {
                let menu = try XCTUnwrap(legal.finance)
                for row in fin.rows {
                    checkRow(s, row)
                    rows += 1; greyed += row.isGreyed ? 1 : 0
                    if let amt = row.amount {
                        let opt = amt.verb == .borrow ? menu.borrow : menu.repay
                        XCTAssertEqual(row.isAvailable, opt.availability.isAvailable)
                        if case .unavailable(let r) = opt.availability {
                            XCTAssertEqual(row.reason, r)
                            XCTAssertEqual(availability(s, amt.verb == .borrow ? .borrow(1) : .repay(1)), .unavailable(r))
                        } else if let lo = opt.range?.lowerBound {
                            XCTAssertTrue(availability(s, amt.verb == .borrow ? .borrow(lo) : .repay(lo)).isAvailable)
                        }
                        XCTAssertEqual(amt.range, opt.range)
                    }
                }
                XCTAssertEqual(fin.rows.filter(\.isGreyed).count,
                               fin.rows.filter { !$0.isAvailable }.count)
            }
            if let act = ActionsMenuModel(legal, state: s) {
                let menu = try XCTUnwrap(legal.actions)
                for row in act.rows {
                    checkRow(s, row)
                    rows += 1; greyed += row.isGreyed ? 1 : 0
                    for t in row.targets { checkRow(s, t) }
                    if let amt = row.amount {
                        XCTAssertEqual(amt.verb, .lobby)
                        XCTAssertEqual(row.isAvailable, menu.lobby.availability.isAvailable)
                        if case .unavailable(let r) = menu.lobby.availability {
                            XCTAssertEqual(row.reason, r)
                            XCTAssertEqual(availability(s, .lobby(s.cfg.lobbyMin)), .unavailable(r))
                        }
                    }
                    if row.id == "audit" {
                        XCTAssertEqual(row.isAvailable, menu.audit.availability.isAvailable)
                        XCTAssertEqual(row.targets.count, menu.auditTargets.count)
                    }
                }
                XCTAssertEqual(act.rows.count, 1 + 4 + 3 + 3 + 3 + 1 + 1)
            }
        }
        XCTAssertEqual(seen, [.event, .finance, .actions])
        XCTAssertGreaterThan(greyed, 100, "greyed rows exercised")
        XCTAssertGreaterThan(rows, 1000)
        XCTAssertGreaterThan(agHeld, 0, "an Attorney General state is sampled")
    }

    func testNoMenuOutsideItsPhase() {
        let s = GameSession(seed: 7)
        let legal = s.legal
        XCTAssertNotNil(EventCardModel(legal))
        XCTAssertNil(FinanceMenuModel(legal, state: s.state))
        XCTAssertNil(ActionsMenuModel(legal, state: s.state))
    }

    func testEventCardModelForSeed7() throws {
        let s = GameSession(seed: 7)
        let m = try XCTUnwrap(EventCardModel(s.legal))
        XCTAssertTrue(m.title.hasPrefix("Event card: "))
        XCTAssertEqual(m.options.map(\.choice), ["A", "B"])
        for o in m.options where o.isAvailable {
            XCTAssertTrue(o.title.hasPrefix("Option \(o.choice): "))
        }
    }

    // MARK: Dashboard

    func testDashboardNewGame() {
        let s = GameSession(seed: 7).state
        let d = DashboardModel(s)
        XCTAssertEqual(d.quarter, 1)
        XCTAssertEqual(d.quarters, 12)
        XCTAssertEqual(d.phase, "Event")
        XCTAssertEqual(d.phaseKey, .event)
        XCTAssertEqual(d.riskLevel, .calm)
        XCTAssertEqual(d.cashText, "$20.00M")
        XCTAssertEqual(d.debtText, "$0.00M")
        XCTAssertEqual(d.influence, 10)
        XCTAssertEqual(d.heat, 5)
        XCTAssertEqual(d.indictLine, "Antitrust Risk 5 (indicted at 100)")
        XCTAssertEqual(d.dojLine, "DOJ probe chance at this Antitrust Risk: \(Fmt.pct(dojP(5, false, s.cfg)))")
        XCTAssertTrue(d.dojNote.contains("post-settlement risk"))
        XCTAssertNil(d.agShiftNote)
        XCTAssertEqual(d.apLine, "Action points 2/2   finance actions 0/16")
        XCTAssertEqual(d.firms.count, 4)
        XCTAssertEqual(d.firms[0].name, "C1")
        XCTAssertEqual(d.firms[0].status, "CONTROLLED")      // spec: start with 2 seats of C1
        XCTAssertEqual(d.firms[0].seatsText, "2/3")
        XCTAssertEqual(d.firms[1].status, "independent")
        XCTAssertEqual(d.firms[1].timersText, "-")
        XCTAssertEqual(d.offices.count, 3)
        XCTAssertFalse(d.offices[0].held)
        XCTAssertTrue(d.offices[0].detail.hasPrefix("not held  capture cost 25 Influence"))
        XCTAssertTrue(d.activeEffects.isEmpty)
    }

    func testDashboardHeldOfficeAndTimersOnSampledStates() throws {
        var sawHeld = false, sawTimers = false, sawEffect = false
        for s in try sampleStates() {
            let d = DashboardModel(s)
            for o in d.offices where o.held {
                sawHeld = true
                XCTAssertTrue(o.detail.hasPrefix("HELD  loyalty"))
                XCTAssertTrue(o.usesText.contains("/"))
            }
            if d.firms.contains(where: { !$0.timers.isEmpty }) { sawTimers = true }
            if !d.activeEffects.isEmpty { sawEffect = true }
            XCTAssertEqual(d.score, positionScore(s))
            XCTAssertEqual(d.dMax, MVEEngine.dMax(s))
            XCTAssertEqual(d.phaseKey, PhaseKey(s.phase))
            XCTAssertEqual(d.riskLevel == .investigation, d.dojBp > 0 && d.heat < d.indictHeat)
        }
        XCTAssertTrue(sawHeld && sawTimers && sawEffect)
    }

    func testRiskLevelBoundaries() {
        let cfg = Config.default
        let withoutAG: [(Int, RiskLevel)] = [
            (0, .calm), (49, .calm), (50, .watched), (60, .watched), (61, .investigation),
            (99, .investigation), (100, .indicted), (140, .indicted),
        ]
        for (h, want) in withoutAG { XCTAssertEqual(RiskLevel.of(heat: h, agHeld: false, cfg: cfg), want, "heat \(h)") }
        // The Attorney General moves the probe start from 61 to 71.
        let withAG: [(Int, RiskLevel)] = [
            (49, .calm), (50, .watched), (61, .watched), (70, .watched), (71, .investigation), (100, .indicted),
        ]
        for (h, want) in withAG { XCTAssertEqual(RiskLevel.of(heat: h, agHeld: true, cfg: cfg), want, "AG heat \(h)") }
    }

    func testPhaseKeyCoversEveryEnginePhase() {
        let phases: [Phase] = [.event, .finance, .actions, .aiRivals, .settlement, .heatDoj, .runOver]
        XCTAssertEqual(phases.map { PhaseKey($0) }, PhaseKey.allCases)
    }

    // MARK: VoiceOver

    func testVoiceOverLabelsForSevenItems() {
        let d = DashboardModel(GameSession(seed: 7).state)
        let l = d.labels
        XCTAssertEqual(l.cash, "Cash, 20.00 million dollars")
        XCTAssertEqual(l.debt, "Debt, 0.00 million dollars")
        XCTAssertTrue(l.dMax.hasPrefix("Credit limit D max, "))
        XCTAssertEqual(l.influence, "Influence, 10 points")
        XCTAssertEqual(l.heat, "Antitrust Risk, 5 of 100. Indicted at 100")
        XCTAssertTrue(l.doj.hasPrefix("DOJ probe chance at this Antitrust Risk, ") && l.doj.hasSuffix(" percent"))
        XCTAssertTrue(l.score.hasPrefix("Net worth score S, "))
        for t in [l.cash, l.debt, l.dMax, l.influence, l.heat, l.doj, l.score] {
            XCTAssertFalse(t.isEmpty)
            XCTAssertFalse(t.contains("$") || t.contains("%"), t)
        }
    }

    // MARK: Quarter summary (pinned golden quarter)

    /// Pinned list generated by tools/mve_ref/play.py `summarize_quarter` run on the Python reference engine for
    /// covx/default_010_2677172609627690456.jsonl, 11th accepted advance, with `play.money` replaced by the same
    /// $x.xxM rule as `Fmt.money` (round half away from zero, 10k granularity). Wording and order are play.py's.
    private let goldenQuarter11 = [
        "-- Settlement, quarter 11 --",
        "Shares: C1 13.52% -> 13.33%, C2 22.64% -> 22.45%, C3 29.84% -> 30.50%, C4 34.00% -> 33.72%",
        "Firm profit this quarter (Pi): C1 $5.11M, C2 $1.44M, C3 $3.90M, C4 $9.49M",
        "Retainers paid: Regulator",
        "Cash $2.24M -> $0.00M (-$2.24M), debt $22.52M -> $10.34M",
        "Antitrust Risk 83 -> 73",
        "DOJ roll: chance 69.00%, rolled 5921 of 10000 -> HIT, a divestiture follows.",
        "DIVESTITURE: forced to give up seat 2 of C1 for $10.20M.",
        "Margin call: $1.98M of your cash was swept to the lenders.",
        "Net-worth score S now $17.47M",
    ]

    func testGoldenQuarterSummaryMatchesPinnedList() throws {
        let g = try accepted(Fixtures.covx, "default_010_2677172609627690456.jsonl")
        var s = GameSession(seed: g.seed)
        var adv = 0
        var record: AdvanceRecord?
        for a in g.actions {
            let (n, r) = s.applying(a)
            guard case .accepted = r else { XCTFail("rejected \(a)"); return }
            s = n
            if a == .advance || a == .endActions {
                adv += 1
                if adv == 11 { record = s.lastAdvance(); break }
            }
        }
        let m = QuarterSummaryModel(try XCTUnwrap(record))
        XCTAssertEqual(m.lines, goldenQuarter11)
        XCTAssertEqual(m.quarter, 11)
        XCTAssertEqual(m.retainersPaid, ["Regulator"])
        XCTAssertEqual(m.shareChanges.count, 4)
        XCTAssertEqual(m.cashBefore, 2236)
        XCTAssertEqual(m.cashAfter, 0)
        XCTAssertEqual(m.heatBefore, 83)
        XCTAssertEqual(m.heatAfter, 73)
        XCTAssertEqual(m.dojLine, "DOJ roll: chance 69.00%, rolled 5921 of 10000 -> HIT, a divestiture follows.")
        XCTAssertFalse(m.indicted)
        XCTAssertNil(m.indictmentLine)
        XCTAssertEqual(m.cashLine, "Cash $2.24M -> $0.00M (-$2.24M), debt $22.52M -> $10.34M")
    }

    func testIndictmentLineOnAnIndictedRun() throws {
        for n in names(Fixtures.covx) {
            let g = try accepted(Fixtures.covx, n)
            var s = GameSession(seed: g.seed)
            for a in g.actions {
                let (nx, r) = s.applying(a)
                guard case .accepted = r else { break }
                s = nx
                if (a == .advance || a == .endActions), s.state.indicted != 0 {
                    let m = QuarterSummaryModel(try XCTUnwrap(s.lastAdvance()))
                    XCTAssertTrue(m.indicted)
                    XCTAssertEqual(m.indictmentLine, "You were INDICTED (Antitrust Risk reached 100).")
                    XCTAssertTrue(m.lines.contains("You were INDICTED (Antitrust Risk reached 100)."))
                    return
                }
            }
        }
        throw XCTSkip("no indicted covx game")
    }

    func testEveryEventHasPlainWords() {
        let events: [Event] = [
            .eventDrawn(card: 4, choice: .b), .stanceSet(firm: 0, stance: 1), .retainerSet(office: 1, on: 1),
            .borrowed(1500), .repaid(500), .financeEnded, .seatBought(firm: 2, seatNo: 1, price: 4000),
            .controlGained(2), .officeCaptured(0), .reinforced(office: 0, loyalty: 80), .lobby(spent: 2000, influence: 4),
            .prSpin(10), .targetedAudit(3), .quashProbe(15), .emergencySubsidy(12000),
            .counterLobby(office: 1, loyalty: 60), .officeLost(2), .heatUpdated(40),
            .dojRoll(p: 2700, roll: 10, hit: false), .divestiture(firm: 1, seatNo: 2, proceeds: 3000),
            .runLost("x"), .runOver(5), .settle(.sharesUpdated([2500, 2500, 2500, 2500])),
            .settle(.marginCallSweep(10)), .settle(.marginCallSold(firm: 0, seatNo: 1, proceeds: 10)),
            .settle(.bankruptcy), .rejected(.insufficientCash),
        ]
        for e in events { XCTAssertFalse((EventText.line(e) ?? "").isEmpty, e.tag) }
        XCTAssertNil(EventText.line(.event(card: 1, choice: .a)))
        XCTAssertEqual(EventText.line(.eventDrawn(card: 4, choice: .b)), "Event card Credit Crunch, you chose option B.")
        XCTAssertEqual(EventText.line(.rejected(.insufficientCash)), "Rejected: insufficientCash (not enough cash)")
    }

    // MARK: Run over and history

    func testRunOverModel() throws {
        let g = try Fixtures.runOverGame()
        var s = GameSession(seed: g.seed)
        for a in g.actions { s = s.applying(a).0 }
        let m = RunOverModel(s.state)
        XCTAssertTrue(["survived", "indicted", "bankrupt"].contains(m.status))
        XCTAssertEqual(m.headline, "RUN OVER: \(m.status.uppercased())")
        XCTAssertEqual(m.score, s.state.score)
        XCTAssertEqual(m.yardsticks.map(\.median), [95027, 162540, 156765])
        XCTAssertEqual(m.yardstickNote, "yardsticks, not targets")
        XCTAssertTrue(m.comparison.contains("yardsticks, not targets"))
        XCTAssertTrue(m.finalPosition.hasPrefix("Final position: cash "))
    }

    func testHistoryModel() {
        let a = RunRecord(finalHash: "a", score: 50_000, status: .completed, quarter: 12, endedAt: 1_700_000_000, abandoned: false)
        let b = RunRecord(finalHash: "b", score: -2_000, status: .indicted, quarter: 7, endedAt: 1_700_086_400, abandoned: false)
        let c = RunRecord(finalHash: "c", score: 900_000, status: .abandoned, quarter: 3, endedAt: 1_700_172_800, abandoned: true)
        let m = HistoryModel([a, b, c])
        XCTAssertEqual(m.rows.map(\.finalHash), ["c", "b", "a"])
        XCTAssertEqual(m.rows.map(\.status), ["abandoned", "indicted", "survived"])
        XCTAssertEqual(m.rows[2].date, "2023-11-14")
        XCTAssertEqual(m.rows[2].scoreText, "$50.00M")
        XCTAssertEqual(m.rows[1].scoreText, "-$2.00M")
        XCTAssertEqual(m.bestScoreText, "$50.00M")
        XCTAssertEqual(m.rows[1].accessibilityLabel, "2023-11-15, indicted, quarter 7, score minus 2.00 million dollars")
        XCTAssertNil(HistoryModel([]).bestScoreText)
    }
}
