// Presenters (plan section 6 V6): pure functions from engine read-only values to display models. Foundation is
// allowed here, SwiftUI is not. Integers only: every number is formatted with integer division and remainder.
// Mirrors tools/mve_ref/play.py (content model, reason texts, wording). No type here mentions a game session.
import Foundation
import MVEEngine

// MARK: Formatting

public enum Fmt {
    /// Whole number with thousands separators: 1234567 -> "1,234,567", -5 -> "-5".
    public static func int(_ n: Int) -> String {
        let digits = String(n.magnitude)
        var out = ""
        for (i, ch) in digits.enumerated() {
            if i > 0 && (digits.count - i) % 3 == 0 { out.append(",") }
            out.append(ch)
        }
        return n < 0 ? "-" + out : out
    }

    /// Money is held in $1k units. Display is millions with two decimals, rounded half away from zero to the
    /// nearest $10k: 20000 -> "$20.00M", 12345 -> "$12.35M" (12.345), -1500 -> "-$1.50M", 1234567 -> "$1,234.57M".
    /// A negative value that rounds to zero shows "$0.00M" (never "-$0.00M").
    public static func money(_ k: Int) -> String {
        let body = moneyBody(k.magnitude)
        return (k < 0 && body != moneyBody(0)) ? "-" + body : body
    }

    private static func moneyBody(_ magnitude: UInt) -> String {
        let hundredths = (magnitude + 5) / 10          // units of $10k = hundredths of a million
        let whole = hundredths / 100
        let frac = hundredths % 100
        return "$" + int(Int(whole)) + "." + (frac < 10 ? "0" : "") + String(frac) + "M"
    }

    /// "+$1.50M" / "-$1.50M" (zero is "+$0.00M").
    public static func signedMoney(_ k: Int) -> String {
        (k < 0 ? "-" : "+") + moneyBody(k.magnitude)
    }

    /// "+12" / "-12" with separators.
    public static func signedInt(_ n: Int) -> String {
        (n < 0 ? "-" : "+") + int(Int(n.magnitude))
    }

    /// Basis points to a percent string: 2393 -> "23.93%", -50 -> "-0.50%".
    public static func pct(_ bp: Int) -> String {
        let m = bp.magnitude
        let whole = m / 100
        let frac = m % 100
        return (bp < 0 ? "-" : "") + String(whole) + "." + (frac < 10 ? "0" : "") + String(frac) + "%"
    }

    /// Spoken money for VoiceOver: 20000 -> "20.00 million dollars", -1500 -> "minus 1.50 million dollars".
    public static func spokenMoney(_ k: Int) -> String {
        let m = money(k)
        let neg = m.hasPrefix("-")
        var body = neg ? String(m.dropFirst()) : m
        body.removeFirst()          // "$"
        body.removeLast()           // "M"
        return (neg ? "minus " : "") + body + " million dollars"
    }

    public static func firmName(_ i: Int) -> String { "C\(i + 1)" }

    /// Unix seconds (UTC) to "YYYY-MM-DD" by integer civil-from-days arithmetic.
    public static func date(unixSeconds t: Int) -> String {
        var days = t / 86_400
        if t % 86_400 < 0 { days -= 1 }
        let z = days + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        let y = yoe + era * 400 + (m <= 2 ? 1 : 0)
        func two(_ v: Int) -> String { v < 10 ? "0\(v)" : "\(v)" }
        return "\(y)-\(two(m))-\(two(d))"
    }
}

// MARK: Content names

public enum Names {
    public static let stances = ["Standard", "Predatory", "Gouge"]
    public static let offices = ["Regulator", "Attorney General", "Senate Chair"]
    public static let powers = ["audit a rival", "quash a probe", "emergency subsidy"]

    public static func stance(_ i: Int) -> String { stances.indices.contains(i) ? stances[i] : "?" }
    public static func office(_ i: Int) -> String { offices.indices.contains(i) ? offices[i] : "?" }

    public static func phase(_ p: Phase) -> String {
        switch p {
        case .event: return "Event"
        case .finance: return "Finance"
        case .actions: return "Actions"
        case .aiRivals: return "Rivals"
        case .settlement: return "Settlement"
        case .heatDoj: return "Risk and DOJ"
        case .runOver: return "Run over"
        }
    }

    public static func status(_ s: GameState) -> String {
        s.indicted != 0 ? "indicted" : s.bankrupt != 0 ? "bankrupt" : "survived"
    }
}

// MARK: Reason texts (port of play.py REASONS, keyed by RejectReason)

public enum ReasonText {
    public static func text(_ r: RejectReason) -> String {
        switch r {
        case .wrongPhase: return "not allowed in this phase"
        case .malformedAction: return "malformed action"
        case .choiceNotOffered: return "that option is not offered"
        case .badFirm: return "no such firm"
        case .badStance: return "no such stance"
        case .firmNotControlled: return "you do not control this firm (need 2+ seats)"
        case .borrowOutOfRange: return "amount is outside your credit room (D_max minus debt)"
        case .repayOutOfRange: return "amount must be 1 up to min(cash, debt)"
        case .allSeatsHeld: return "you already hold all 3 seats"
        case .divestLock: return "divestiture lock: cannot buy seats here yet"
        case .insufficientCash: return "not enough cash"
        case .insufficientInfluence: return "not enough Influence"
        case .noActionPoints: return "no action points left this quarter"
        case .financeCapReached: return "finance action cap reached this quarter"
        case .badOffice: return "no such office"
        case .officeAlreadyHeld: return "you already hold this office"
        case .recaptureBlocked: return "recapture cooldown still running"
        case .officeNotHeld: return "you do not hold this office"
        case .lobbyTooSmall: return "lobby spend is below the minimum"
        case .prUsedThisQuarter: return "PR spin already used this quarter"
        case .powerUsedThisQuarter: return "this office's power was already used this quarter"
        case .powerCapReached: return "this office's power is used up for the run"
        case .badTarget: return "invalid target firm"
        case .targetControlled: return "cannot target a firm you control"
        // Swift-only guards (no play.py text)
        case .malformedState: return "the game state is damaged; start a new run"
        case .amountTooLarge: return "that amount is too large"
        }
    }

    /// play.py `reason_text`: "code (plain words)".
    public static func withCode(_ r: RejectReason) -> String { "\(r.rawValue) (\(text(r)))" }
}

// MARK: Yardsticks (role-bot medians, r16-defaults report; yardsticks, not targets)

public struct Yardstick: Equatable, Sendable {
    public let label: String
    public let bot: String
    public let median: Int
}

public enum Yardsticks {
    public static let conservative = 95027
    public static let politicalV3 = 162540
    public static let aggressiveV5 = 156765
    public static let note = "yardsticks, not targets"

    public static let all: [Yardstick] = [
        Yardstick(label: "Conservative", bot: "conservative", median: conservative),
        Yardstick(label: "Political", bot: "political_v3", median: politicalV3),
        Yardstick(label: "Aggressive", bot: "aggressive_v5", median: aggressiveV5),
    ]

    /// play.py `comparison_line` wording.
    public static func comparisonLine(score: Int) -> String {
        let parts = all.map { "\($0.label) \(Fmt.money($0.median))" }.joined(separator: ", ")
        let rel = all.map { y -> String in
            "\(score > y.median ? "above" : score == y.median ? "equal to" : "below") \(y.label)"
        }.joined(separator: ", ")
        return "Role-bot medians (1000 seeds, \(note)): \(parts). Your score \(Fmt.money(score)) is \(rel)."
    }
}

// MARK: VoiceOver labels (spoken forms of the seven key numbers)

public enum VoiceOver {
    public static func cash(_ k: Int) -> String { "Cash, \(Fmt.spokenMoney(k))" }
    public static func debt(_ k: Int) -> String { "Debt, \(Fmt.spokenMoney(k))" }
    public static func dMax(_ k: Int) -> String { "Credit limit D max, \(Fmt.spokenMoney(k))" }
    public static func influence(_ n: Int) -> String { "Influence, \(n) points" }
    public static func heat(_ h: Int, indictAt: Int) -> String { "Antitrust Risk, \(h) of \(indictAt). Indicted at \(indictAt)" }
    public static func doj(_ bp: Int) -> String { "DOJ probe chance at this Antitrust Risk, \(Fmt.pct(bp).dropLast()) percent" }
    public static func score(_ k: Int) -> String { "Net worth score S, \(Fmt.spokenMoney(k))" }
}
