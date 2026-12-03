import Foundation
@testable import MVEEngine

/// Test-only Swift twin of tools/mve_ref/randplay.py (plan S9: seeded random play, no system random).
/// Candidates, weights and RNG discipline are the reference's, so the same player seed reproduces the same
/// action list; `testCoverage_swiftRandomPlayerReproducesPythonCovActions` proves it on the cov files.
/// Actions are [JSONScalar] so the 2-element usePower forms of the reference survive unchanged.
struct RandomPlayer {
    static let amounts = [1000, 2000, 5000, 10000]
    static let financeAttemptCap = 30
    static let actionAttemptCap = 12
    static let endActions: Set<String> = ["endFinance", "endActions", "advance"]

    var rng: SplitMix64
    let profile: Int
    private var key: (Int, Phase)? = nil
    private var attempts = 0

    init(seed: UInt64) {
        rng = SplitMix64(state: seed)
        profile = Int(rng.bounded(4))
    }

    static func menu(_ maximum: Int) -> [Int] {
        var out = amounts.filter { $0 <= maximum }
        if maximum >= 1 && !out.contains(maximum) { out.append(maximum) }
        out.append(maximum + 1)
        return out
    }

    private static func a(_ name: String, _ args: JSONScalar...) -> [JSONScalar] { [.string(name)] + args }

    static func candidates(_ s: GameState) -> [[JSONScalar]] {
        switch s.phase {
        case .event:
            return [a("chooseEvent", .string("A")), a("chooseEvent", .string("B"))]
        case .finance:
            var out: [[JSONScalar]] = []
            for (i, f) in s.firms.enumerated() where f.seats >= 2 {
                for st in 0...2 { out.append(a("setStance", .int(i), .int(st))) }
            }
            for o in 0..<3 {
                out.append(a("setRetainer", .int(o), .bool(true)))
                out.append(a("setRetainer", .int(o), .bool(false)))
            }
            let room = max(0, dMax(s) - s.debt)
            for k in menu(room) { out.append(a("borrow", .int(k))) }
            for k in menu(min(s.cash, s.debt)) { out.append(a("repay", .int(k))) }
            out.append(a("endFinance"))
            return out
        case .actions:
            var out: [[JSONScalar]] = []
            var lob = amounts.filter { $0 <= s.cash }
            if s.cash >= 1000 && !lob.contains(s.cash) { lob.append(s.cash) }
            lob.append(s.cash + 1)
            lob.append(500)
            for k in lob { out.append(a("lobby", .int(k))) }
            for i in 0..<4 { out.append(a("buySeat", .int(i))) }
            for o in 0..<3 {
                out.append(a("captureOffice", .int(o)))
                out.append(a("reinforce", .int(o)))
            }
            for t in 0..<4 { out.append(a("usePower", .int(0), .int(t))) }
            out.append(a("usePower", .int(1)))
            out.append(a("usePower", .int(2)))
            out.append(a("prSpin"))
            out.append(a("endActions"))
            out.append(a("advance"))
            return out
        default:
            return []
        }
    }

    private static func verb(_ x: [JSONScalar]) -> String {
        if case .string(let v) = x[0] { return v }
        return ""
    }

    private func weight(_ x: [JSONScalar]) -> Int {
        let name = Self.verb(x)
        if profile == 1 && ["borrow", "buySeat", "setStance"].contains(name) { return 3 }
        if profile == 3 {
            if name == "lobby" { return 6 }
            if name == "captureOffice" || name == "reinforce" { return 0 }
            return 1
        }
        if profile == 2 && ["lobby", "captureOffice", "usePower", "reinforce", "setRetainer"].contains(name) { return 3 }
        return 1
    }

    mutating func choose(_ s: GameState) -> [JSONScalar] {
        let cands = Self.candidates(s)
        if cands.isEmpty { return Self.a("advance") }
        if s.phase == .event { return cands[Int(rng.bounded(UInt64(cands.count)))] }
        if key == nil || key! != (s.q, s.phase) {
            key = (s.q, s.phase)
            attempts = 0
        }
        attempts += 1
        let ends = cands.filter { Self.endActions.contains(Self.verb($0)) }
        let cap = s.phase == .finance ? Self.financeAttemptCap : Self.actionAttemptCap
        if attempts >= cap || rng.bounded(6) == 0 {
            return ends[Int(rng.bounded(UInt64(ends.count)))]
        }
        let body = cands.filter { !Self.endActions.contains(Self.verb($0)) }
        let weights = body.map { weight($0) }
        var pick = Int(rng.bounded(UInt64(weights.reduce(0, +))))
        for (x, w) in zip(body, weights) {
            if pick < w { return x }
            pick -= w
        }
        return body[body.count - 1]
    }
}
