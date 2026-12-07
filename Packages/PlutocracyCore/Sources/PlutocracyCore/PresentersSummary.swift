// Plain-words event lines, quarter summary, run-over screen and history (play.py `say`, `summarize_quarter`,
// `final_lines`, `comparison_line`). Integers only.
import Foundation
import MVEEngine

public enum EventText {
    /// One plain-words line for an engine event; nil for events that carry no line of their own.
    public static func line(_ e: Event) -> String? {
        switch e {
        case .event: return nil
        case .eventDrawn(let card, let choice):
            let name = eventCardNames.indices.contains(card - 1) ? eventCardNames[card - 1] : "card \(card)"
            return "Event card \(name), you chose option \(choice.rawValue)."
        case .stanceSet(let f, let st): return "\(Fmt.firmName(f)) stance is now \(Names.stance(st))."
        case .retainerSet(let o, let on): return "Retainer for \(Names.office(o)) is now \(on != 0 ? "ON" : "off")."
        case .borrowed(let k): return "Borrowed \(Fmt.money(k))."
        case .repaid(let k): return "Repaid \(Fmt.money(k)) of debt."
        case .financeEnded: return "Finance phase ended."
        case .seatBought(let f, let n, let p): return "Bought seat \(n) of \(Fmt.firmName(f)) for \(Fmt.money(p))."
        case .controlGained(let f): return "You now control \(Fmt.firmName(f))."
        case .officeCaptured(let o): return "Captured the \(Names.office(o)) office."
        case .reinforced(let o, let l): return "Reinforced \(Names.office(o)): loyalty is now \(l)."
        case .lobby(let x, let di): return "Lobbied with \(Fmt.money(x)): +\(di) Influence."
        case .prSpin(let a): return "PR spin: Antitrust Risk -\(a)."
        case .targetedAudit(let t):
            return "Audit launched on \(Fmt.firmName(t)) (its margin suffers, seats get cheaper, Antitrust Risk up)."
        case .quashProbe(let a): return "Probe quashed: Antitrust Risk -\(a)."
        case .emergencySubsidy(let c): return "Emergency subsidy received: +\(Fmt.money(c)) cash (and Antitrust Risk up)."
        case .counterLobby(let o, let l): return "Rival counter-lobbying: \(Names.office(o)) loyalty fell to \(l)."
        case .settle(let se):
            switch se {
            case .sharesUpdated(let v):
                return "Market shares now: " + v.enumerated().map { "\(Fmt.firmName($0.offset)) \(Fmt.pct($0.element))" }
                    .joined(separator: ", ")
            case .marginCallSweep(let p): return "Margin call: \(Fmt.money(p)) of your cash was swept to the lenders."
            case .marginCallSold(let f, let n, let p):
                return "MARGIN CALL: a seat of \(Fmt.firmName(f)) (seat \(n)) was force-sold for \(Fmt.money(p))."
            case .bankruptcy: return "BANKRUPTCY: you cannot cover your debt."
            }
        case .heatUpdated(let h): return "Antitrust Risk after the quarter's update: \(h)."
        case .officeLost(let o): return "You LOST the \(Names.office(o)) office (loyalty fell too low)."
        case .dojRoll(let p, let roll, let hit):
            return "DOJ roll: chance \(Fmt.pct(p)), rolled \(roll) of 10000 -> "
                + (hit ? "HIT, a divestiture follows" : "miss") + "."
        case .divestiture(let f, let n, let p):
            return "DIVESTITURE: forced to give up seat \(n) of \(Fmt.firmName(f)) for \(Fmt.money(p))."
        case .runLost(let r): return "RUN LOST: \(r)."
        case .runOver(let s): return "Run over. Final score \(Fmt.money(s))."
        case .rejected(let r): return "Rejected: " + ReasonText.withCode(r)
        }
    }

    public static func lines(_ events: [Event]) -> [String] { events.compactMap(line) }
}

public struct ShareChange: Equatable, Sendable {
    public let firm: String
    public let before: String
    public let after: String
    public var text: String { "\(firm) \(before) -> \(after)" }
}

public struct QuarterSummaryModel: Equatable, Sendable {
    public let quarter: Int
    public let title: String
    public let shareChanges: [ShareChange]
    public let profits: [String]            // "C1 $4.80M"
    public let retainersPaid: [String]
    public let cashBefore: Int
    public let cashAfter: Int
    public let debtBefore: Int
    public let debtAfter: Int
    public let heatBefore: Int
    public let heatAfter: Int
    public let eventLines: [String]         // plain words, DOJ line included, no summary-duplicated lines
    public let dojLine: String?
    public let indicted: Bool
    public let indictmentLine: String?
    public let score: Int
    /// The whole summary as play.py prints it (without the leading blank line).
    public let lines: [String]

    public var cashLine: String {
        "Cash \(Fmt.money(cashBefore)) -> \(Fmt.money(cashAfter)) (\(Fmt.signedMoney(cashAfter - cashBefore))), "
            + "debt \(Fmt.money(debtBefore)) -> \(Fmt.money(debtAfter))"
    }
    public var heatLine: String { "Antitrust Risk \(heatBefore) -> \(heatAfter)" }

    public init(_ r: AdvanceRecord) {
        let pre = r.pre, post = r.post
        quarter = max(pre.q, 1)
        title = "-- Settlement, quarter \(max(pre.q, 1)) --"
        var shares: [ShareChange] = []
        for e in r.events {
            if case .settle(.sharesUpdated(let v)) = e {
                for (i, x) in v.enumerated() where pre.firms.indices.contains(i) {
                    shares.append(ShareChange(firm: Fmt.firmName(i), before: Fmt.pct(pre.firms[i].share),
                                              after: Fmt.pct(x)))
                }
            }
        }
        shareChanges = shares
        profits = post.firms.enumerated().map { "\(Fmt.firmName($0.offset)) \(Fmt.money($0.element.pi))" }
        retainersPaid = post.offices.enumerated().filter { $0.element.paid != 0 }.map { Names.office($0.offset) }
        cashBefore = pre.cash; cashAfter = post.cash
        debtBefore = pre.debt; debtAfter = post.debt
        heatBefore = pre.heat; heatAfter = post.heat
        var extra: [String] = []
        var doj: String?
        for e in r.events {
            switch e {
            case .settle(.sharesUpdated), .runOver, .heatUpdated, .event, .eventDrawn: continue
            default:
                if let t = EventText.line(e) {
                    extra.append(t)
                    if case .dojRoll = e { doj = t }
                }
            }
        }
        eventLines = extra
        dojLine = doj
        indicted = post.indicted != 0
        indictmentLine = post.indicted != 0 ? "You were INDICTED (Antitrust Risk reached \(post.cfg.indictHeat))." : nil
        score = positionScore(post)

        var out = [title]
        if !shares.isEmpty { out.append("Shares: " + shares.map(\.text).joined(separator: ", ")) }
        out.append("Firm profit this quarter (Pi): " + profits.joined(separator: ", "))
        if !retainersPaid.isEmpty { out.append("Retainers paid: " + retainersPaid.joined(separator: ", ")) }
        out.append("Cash \(Fmt.money(pre.cash)) -> \(Fmt.money(post.cash)) (\(Fmt.signedMoney(post.cash - pre.cash))), "
            + "debt \(Fmt.money(pre.debt)) -> \(Fmt.money(post.debt))")
        out.append("Antitrust Risk \(pre.heat) -> \(post.heat)")
        out.append(contentsOf: extra)
        if let l = indictmentLine { out.append(l) }
        out.append("Net-worth score S now \(Fmt.money(score))")
        lines = out
    }
}

public struct RunOverModel: Equatable, Sendable {
    public let status: String               // "survived" / "indicted" / "bankrupt"
    public let headline: String             // "RUN OVER: SURVIVED"
    public let score: Int
    public let scoreText: String
    public let finalPosition: String        // play.py "Final position" line
    public let yardsticks: [Yardstick]
    public let yardstickNote: String
    public let comparison: String

    public init(_ s: GameState) {
        let st = Names.status(s)
        status = st
        headline = "RUN OVER: \(st.uppercased())"
        score = s.score
        scoreText = "Final score: \(Fmt.money(s.score))"
        finalPosition = "Final position: cash \(Fmt.money(s.cash)), debt \(Fmt.money(s.debt)), Antitrust Risk \(s.heat), "
            + "quarters played \(s.q)"
        yardsticks = Yardsticks.all
        yardstickNote = Yardsticks.note
        comparison = Yardsticks.comparisonLine(score: s.score)
    }
}

public struct HistoryRowModel: Equatable, Sendable, Identifiable {
    public var id: String { finalHash }
    public let finalHash: String
    public let date: String
    public let status: String
    public let quarterText: String
    public let scoreText: String
    public let accessibilityLabel: String
}

public struct HistoryModel: Equatable, Sendable {
    public let rows: [HistoryRowModel]      // newest first
    public let bestScoreText: String?       // best finished (non-abandoned) run
    public let emptyText = "No runs yet."

    public init(_ records: [RunRecord]) {
        let ordered = records.reversed()   // stores append, so newest is last
        rows = ordered.map { r in
            let status = r.abandoned ? "abandoned" : r.status == .completed ? "survived" : r.status.rawValue
            let date = Fmt.date(unixSeconds: r.endedAt)
            let q = "quarter \(r.quarter)"
            return HistoryRowModel(
                finalHash: r.finalHash, date: date, status: status, quarterText: q, scoreText: Fmt.money(r.score),
                accessibilityLabel: "\(date), \(status), \(q), score \(Fmt.spokenMoney(r.score))")
        }
        let finished = records.filter { !$0.abandoned }.map(\.score)
        bestScoreText = finished.max().map(Fmt.money)
    }
}
