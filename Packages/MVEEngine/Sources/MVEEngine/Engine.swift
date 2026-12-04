// Phase machine and reducer (spec v2 sections 4, 6.5, 6.10). Mirrors tools/mve_ref/engine.py.
//
// reduce(state, action) -> (state, events). An illegal action returns the INPUT state unchanged plus
// [.rejected(reason)]. The reason raw strings equal the reference's. Check order (as in the reference):
//   malformed action -> (Swift-only) malformed state -> wrong phase -> [finance cap | action points] ->
//   action-specific checks.
//
// Swift-only deviations (all reject; the reference would raise or use unbounded integers there):
//  - malformedState: firms/offices/deck/cfg arrays of the wrong length, or a current card outside 1...12.
//  - amountTooLarge: a lobby spend x with lobbyMin <= x <= cash whose Influence product would overflow Int64.
// Everything else that takes an Int argument is range-checked against the same bound the reference uses, so no
// hostile Int (Int.min, Int.max, ...) can reach arithmetic.

/// One scalar of a JSON action list (plan SD11). Bool is tried before Int, so `true` is a bool and `1` an int.
public enum JSONScalar: Sendable, Equatable, Codable {
    case int(Int)
    case string(String)
    case bool(Bool)
    case null

    /// Decodes via a Decoder (Foundation's JSONDecoder in tests). NOTE: JSONDecoder erases the literal text, so
    /// `1.0` and `1e2` arrive here as ints. Anything that must reject float literals like the reference
    /// (`_is_int` refuses floats as malformedAction) has to go through `parseList(utf8:)` instead.
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null; return }
        if let b = try? c.decode(Bool.self) { self = .bool(b); return }
        if let i = try? c.decode(Int.self) { self = .int(i); return }
        if let s = try? c.decode(String.self) { self = .string(s); return }
        throw DecodingError.dataCorruptedError(in: c, debugDescription: "not a JSON scalar that fits Int")
    }

    /// Strict parser for one flat JSON array of scalars (`["borrow",1000]`), no Foundation. Returns nil for
    /// anything the reference would treat as a malformed action list: not an array, a nested array/object, a
    /// float literal (any number containing `.`, `e` or `E`, so `1000.0`, `1e2`, `1E2` are rejected even though
    /// they are integral), an integer outside Int64, a leading zero, a lone surrogate escape, bad syntax or
    /// trailing bytes. `true`/`false`/`null`/strings/integers map to the matching case.
    public static func parseList(utf8 bytes: [UInt8]) -> [JSONScalar]? {
        var p = ScalarListParser(b: bytes)
        return p.parse()
    }

    /// Same as `parseList(utf8:)` for a String.
    public static func parseList(_ text: String) -> [JSONScalar]? { parseList(utf8: Array(text.utf8)) }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .int(let i): try c.encode(i)
        case .string(let s): try c.encode(s)
        case .bool(let b): try c.encode(b)
        case .null: try c.encodeNil()
        }
    }

    /// Compact JSON text, as Python's json.dumps(separators=(",", ":")) writes it (ASCII only output).
    public var jsonText: String {
        switch self {
        case .int(let i): return String(i)
        case .bool(let b): return b ? "true" : "false"
        case .null: return "null"
        case .string(let s):
            var out = "\""
            for u in s.utf16 {
                switch u {
                case 0x22: out += "\\\""
                case 0x5C: out += "\\\\"
                case 0x0A: out += "\\n"
                case 0x0D: out += "\\r"
                case 0x09: out += "\\t"
                case 0x08: out += "\\b"
                case 0x0C: out += "\\f"
                case 0x20...0x7E: out += String(Character(Unicode.Scalar(UInt8(u))))
                default:
                    let h = String(u, radix: 16)
                    out += "\\u" + String(repeating: "0", count: 4 - h.count) + h
                }
            }
            return out + "\""
        }
    }
}

/// Hand-written parser behind `JSONScalar.parseList`; see there for the accepted grammar.
private struct ScalarListParser {
    let b: [UInt8]
    var i = 0

    init(b: [UInt8]) { self.b = b }

    mutating func ws() {
        while i < b.count, b[i] == 0x20 || b[i] == 0x09 || b[i] == 0x0A || b[i] == 0x0D { i += 1 }
    }

    mutating func eat(_ c: Character) -> Bool {
        if i < b.count, b[i] == c.asciiValue { i += 1; return true }
        return false
    }

    mutating func parse() -> [JSONScalar]? {
        ws()
        guard eat("[") else { return nil }
        var out: [JSONScalar] = []
        ws()
        if eat("]") { ws(); return i == b.count ? out : nil }
        while true {
            ws()
            guard let v = scalar() else { return nil }
            out.append(v)
            ws()
            if eat(",") { continue }
            if eat("]") { break }
            return nil
        }
        ws()
        return i == b.count ? out : nil
    }

    mutating func literal(_ word: String) -> Bool {
        let w = Array(word.utf8)
        guard i + w.count <= b.count, Array(b[i..<(i + w.count)]) == w else { return false }
        i += w.count
        return true
    }

    mutating func scalar() -> JSONScalar? {
        guard i < b.count else { return nil }
        switch b[i] {
        case 0x22: return string().map { JSONScalar.string($0) }
        case 0x74: return literal("true") ? .bool(true) : nil
        case 0x66: return literal("false") ? .bool(false) : nil
        case 0x6E: return literal("null") ? .null : nil
        case 0x2D, 0x30...0x39: return integer()
        default: return nil
        }
    }

    mutating func integer() -> JSONScalar? {
        var neg = false
        if eat("-") { neg = true }
        guard i < b.count, b[i] >= 0x30, b[i] <= 0x39 else { return nil }
        if b[i] == 0x30, i + 1 < b.count, b[i + 1] >= 0x30, b[i + 1] <= 0x39 { return nil }  // leading zero
        var v = 0
        while i < b.count, b[i] >= 0x30, b[i] <= 0x39 {
            let d = Int(b[i] - 0x30)
            // accumulate negatively so Int.min is representable
            let (m, o1) = v.multipliedReportingOverflow(by: 10)
            let (r, o2) = m.subtractingReportingOverflow(d)
            if o1 || o2 { return nil }
            v = r
            i += 1
        }
        // a float literal (fraction or exponent) is not an int, whatever its value
        if i < b.count, b[i] == 0x2E || b[i] == 0x65 || b[i] == 0x45 { return nil }
        if neg { return .int(v) }
        if v == Int.min { return nil }
        return .int(0 - v)
    }

    mutating func hex4() -> UInt32? {
        guard i + 4 <= b.count else { return nil }
        var v: UInt32 = 0
        for _ in 0..<4 {
            let c = b[i]
            let d: UInt32
            switch c {
            case 0x30...0x39: d = UInt32(c - 0x30)
            case 0x61...0x66: d = UInt32(c - 0x61) + 10
            case 0x41...0x46: d = UInt32(c - 0x41) + 10
            default: return nil
            }
            v = v * 16 + d
            i += 1
        }
        return v
    }

    mutating func string() -> String? {
        guard eat("\"") else { return nil }
        var raw: [UInt8] = []
        while true {
            guard i < b.count else { return nil }
            let c = b[i]
            i += 1
            if c == 0x22 { break }
            if c < 0x20 { return nil }
            if c != 0x5C { raw.append(c); continue }
            guard i < b.count else { return nil }
            let e = b[i]
            i += 1
            switch e {
            case 0x22, 0x5C, 0x2F: raw.append(e)
            case 0x62: raw.append(0x08)
            case 0x66: raw.append(0x0C)
            case 0x6E: raw.append(0x0A)
            case 0x72: raw.append(0x0D)
            case 0x74: raw.append(0x09)
            case 0x75:
                guard var u = hex4() else { return nil }
                if u >= 0xD800 && u <= 0xDBFF {
                    guard i + 1 < b.count, b[i] == 0x5C, b[i + 1] == 0x75 else { return nil }
                    i += 2
                    guard let lo = hex4(), lo >= 0xDC00, lo <= 0xDFFF else { return nil }
                    u = 0x10000 + ((u - 0xD800) << 10) + (lo - 0xDC00)
                } else if u >= 0xDC00 && u <= 0xDFFF {
                    return nil
                }
                guard let sc = Unicode.Scalar(u) else { return nil }
                raw.append(contentsOf: Array(String(Character(sc)).utf8))
            default: return nil
            }
        }
        let text = String(decoding: raw, as: UTF8.self)
        return Array(text.utf8) == raw ? text : nil  // invalid UTF-8 would have been repaired: reject it
    }
}

/// Every verb of the reference reducer. Int arguments are unchecked here; `reduce` range-checks them.
public enum Action: Sendable, Equatable {
    case chooseEvent(String)          // "A" or "B"; any other string is rejected as choiceNotOffered
    case setStance(firm: Int, stance: Int)
    case setRetainer(office: Int, on: Bool)
    case borrow(Int)
    case repay(Int)
    case endFinance
    case lobby(Int)
    case buySeat(firm: Int)
    case captureOffice(Int)
    case reinforce(Int)
    case usePower(office: Int, target: Int?)
    case prSpin
    case endActions
    case advance

    /// Verb name as written in golden files.
    public var name: String {
        switch self {
        case .chooseEvent: return "chooseEvent"
        case .setStance: return "setStance"
        case .setRetainer: return "setRetainer"
        case .borrow: return "borrow"
        case .repay: return "repay"
        case .endFinance: return "endFinance"
        case .lobby: return "lobby"
        case .buySeat: return "buySeat"
        case .captureOffice: return "captureOffice"
        case .reinforce: return "reinforce"
        case .usePower: return "usePower"
        case .prSpin: return "prSpin"
        case .endActions: return "endActions"
        case .advance: return "advance"
        }
    }

    /// Canonical scalar form (usePower always 2 args). Golden lines may carry the 1-arg usePower form; echo
    /// the parsed scalars of the line, not this, when byte-equality with the input matters.
    public var scalars: [JSONScalar] {
        let n = JSONScalar.string(name)
        switch self {
        case .chooseEvent(let c): return [n, .string(c)]
        case .setStance(let f, let st): return [n, .int(f), .int(st)]
        case .setRetainer(let o, let on): return [n, .int(o), .bool(on)]
        case .borrow(let k), .repay(let k), .lobby(let k), .captureOffice(let k), .reinforce(let k):
            return [n, .int(k)]
        case .buySeat(let f): return [n, .int(f)]
        case .usePower(let o, let t): return [n, .int(o), t.map { JSONScalar.int($0) } ?? .null]
        case .endFinance, .prSpin, .endActions, .advance: return [n]
        }
    }

    /// Mirrors the reference `_normalize`: nil for an unknown verb, wrong arity or wrong argument kind
    /// (a bool is never an int; setRetainer takes a bool or int 0/1; usePower's target may be omitted or null).
    public static func parse(_ a: [JSONScalar]) -> Action? {
        guard let first = a.first, case .string(let verb) = first else { return nil }
        let args = Array(a.dropFirst())
        func int(_ i: Int) -> Int? { if case .int(let v) = args[i] { return v } else { return nil } }
        switch verb {
        case "chooseEvent":
            if args.count == 1, case .string(let c) = args[0] { return .chooseEvent(c) }
            return nil
        case "setStance":
            if args.count == 2, let f = int(0), let st = int(1) { return .setStance(firm: f, stance: st) }
            return nil
        case "setRetainer":
            guard args.count == 2, let o = int(0) else { return nil }
            switch args[1] {
            case .bool(let b): return .setRetainer(office: o, on: b)
            case .int(let v) where v == 0 || v == 1: return .setRetainer(office: o, on: v == 1)
            default: return nil
            }
        case "borrow", "repay", "lobby", "buySeat", "captureOffice", "reinforce":
            guard args.count == 1, let v = int(0) else { return nil }
            switch verb {
            case "borrow": return .borrow(v)
            case "repay": return .repay(v)
            case "lobby": return .lobby(v)
            case "buySeat": return .buySeat(firm: v)
            case "captureOffice": return .captureOffice(v)
            default: return .reinforce(v)
            }
        case "usePower":
            guard args.count == 1 || args.count == 2, let o = int(0) else { return nil }
            if args.count == 1 { return .usePower(office: o, target: nil) }
            switch args[1] {
            case .null: return .usePower(office: o, target: nil)
            case .int(let t): return .usePower(office: o, target: t)
            default: return nil
            }
        case "endFinance": return args.isEmpty ? .endFinance : nil
        case "prSpin": return args.isEmpty ? .prSpin : nil
        case "endActions": return args.isEmpty ? .endActions : nil
        case "advance": return args.isEmpty ? .advance : nil
        default: return nil
        }
    }

    private var isFinance: Bool {
        switch self {
        case .setStance, .setRetainer, .borrow, .repay: return true
        default: return false
        }
    }
    private var isActionPoint: Bool {
        switch self {
        case .lobby, .buySeat, .captureOffice, .reinforce, .usePower, .prSpin: return true
        default: return false
        }
    }
    fileprivate func allowed(in phase: Phase) -> Bool {
        switch phase {
        case .event:
            if case .chooseEvent = self { return true }
            return false
        case .finance:
            if case .endFinance = self { return true }
            return isFinance
        case .actions:
            if case .endActions = self { return true }
            if case .advance = self { return true }
            return isActionPoint
        case .aiRivals, .settlement, .heatDoj, .runOver:
            return false
        }
    }
}

/// Card of the current quarter: deck[max(q,1) - 1] (a fresh game at q == 0 is about to play Q1). nil when the
/// index or the card is out of range (the reference would raise).
public func currentCard(_ state: GameState) -> Int? {
    let i = max(state.q, 1) - 1
    guard i < state.deck.count else { return nil }
    let c = state.deck[i]
    return c >= 1 && c <= 12 ? c : nil
}

private func shapeOK(_ s: GameState) -> Bool {
    let c = s.cfg
    return s.firms.count == nFirms && s.offices.count == nOffices && s.deck.count == 12
        && c.baseShare.count == nFirms && c.baseMargin.count == nFirms
        && c.captureCost.count == nOffices && c.retainer.count == nOffices
        && c.powerCap.count == nOffices && c.quashHeat.count == nOffices
}

private func rejected(_ s: GameState, _ r: RejectReason) -> (GameState, [Event]) {
    (s, [.rejected(r)])
}

private func checkFirm(_ i: Int) throws(RejectReason) {
    if i < 0 || i >= nFirms { throw .badFirm }
}

private func chooseEvent(_ state: GameState, _ choice: String) throws(RejectReason) -> (GameState, [Event]) {
    var s = state
    if s.q == 0 { s.q = 1 }
    guard let card = currentCard(s) else { throw .malformedState }
    let offered: [EventChoice] = s.cfg.calibration ? [.a, .b] : eventOptions(s, card)
    guard let ch = EventChoice(rawValue: choice), offered.contains(ch) else { throw .choiceNotOffered }
    var ev: [Event] = [.eventDrawn(card: card, choice: ch)]
    if !s.cfg.calibration {
        let (s2, rev) = resolveEvent(s, card: card, choice: ch)
        s = s2
        ev.append(contentsOf: rev)
    }
    s.phase = .finance
    s.financeActions = 0
    return (s, ev)
}

private func setStance(_ state: GameState, _ i: Int, _ stance: Int) throws(RejectReason) -> (GameState, [Event]) {
    try checkFirm(i)
    if stance != stanceStandard && stance != stancePredatory && stance != stanceGouge { throw .badStance }
    if state.firms[i].seats < 2 { throw .firmNotControlled }
    var s = state
    s.firms[i].stance = stance
    return (s, [.stanceSet(firm: i, stance: stance)])
}

private func borrow(_ state: GameState, _ k: Int) throws(RejectReason) -> (GameState, [Event]) {
    let room = max(0, dMax(state) - state.debt)
    if k < 1 || k > room { throw .borrowOutOfRange }
    var s = state
    s.cash += k
    s.debt += k
    return (s, [.borrowed(k)])
}

private func repay(_ state: GameState, _ k: Int) throws(RejectReason) -> (GameState, [Event]) {
    if k < 1 || k > min(state.cash, state.debt) { throw .repayOutOfRange }
    var s = state
    s.cash -= k
    s.debt -= k
    return (s, [.repaid(k)])
}

/// Spec 6.5. The player always buys seat n+1 (fixed prefix order).
private func buySeat(_ state: GameState, _ i: Int) throws(RejectReason) -> (GameState, [Event]) {
    try checkFirm(i)
    let cfg = state.cfg
    let f = state.firms[i]
    if f.seats >= 3 { throw .allSeatsHeld }
    if f.divestLock > 0 { throw .divestLock }
    let seatNo = f.seats + 1
    let price = seatPrice(max(f.v, f.fund), seatNo, state.heat, f.auditTimer > 0, cfg)
    if state.cash < price { throw .insufficientCash }
    if seatNo == 3 && state.influence < cfg.seat3Influence { throw .insufficientInfluence }
    var s = state
    let wasIndependent = f.seats < 2  // A7: tested before the purchase resolves
    s.cash -= price
    if seatNo == 3 { s.influence -= cfg.seat3Influence }
    s.firms[i].seats = seatNo
    var ev: [Event] = [.seatBought(firm: i, seatNo: seatNo, price: price)]
    if seatNo == 2 {
        s.heat += f.everDivested != 0 ? cfg.seat2HeatRedivest : cfg.seat2Heat
        s.firms[i].stance = stanceStandard
        ev.append(.controlGained(i))
    }
    if i == 2 && wasIndependent { s.firms[i].defenseTimer = cfg.defenseTimer }
    return (s, ev)
}

/// The lobby Influence product x * coef (after the hot-heat scaling) must fit Int64. The reference uses big
/// integers there; inside the spec bounds this never triggers.
private func lobbyFits(_ x: Int, _ s: GameState) -> Bool {
    let cfg = s.cfg
    var xe = x
    if s.heat >= cfg.seatHotHeat {
        let (p, o) = x.multipliedReportingOverflow(by: cfg.lobbyHotNum)
        if o { return false }
        xe = tdiv(p, cfg.lobbyHotDen)
    }
    return !xe.multipliedReportingOverflow(by: cfg.lobbyCoef).overflow
}

/// Spec 6.10 step 4: independent stances (6.2), then the C4 counter-lobby (A9).
public func aiRivals(_ state: GameState) -> (GameState, [Event]) {
    var s = state
    let cfg = s.cfg
    for i in 0..<s.firms.count where s.firms[i].seats < 2 {
        var stance = stanceStandard
        if i == 2 && !cfg.calibration {
            if s.firms[i].share < cfg.c3PredatoryShareBelow || s.firms[i].defenseTimer > 0 {
                stance = stancePredatory
            }
        }
        s.firms[i].stance = stance
    }
    return counterLobby(s)
}

/// Phases 4-6 atomically: aiRivals -> settlement -> heatDoj. Bankruptcy ends the run with no Heat phase and
/// no DOJ draw (A3). heatPhase is only reached from phase heatDoj, after a non-bankrupt settlement, and always
/// draws its own roll (r = nil).
public func runAutoPhases(_ state: GameState) -> (GameState, [Event]) {
    var s = state
    var ev: [Event] = []
    s.phase = .aiRivals
    let (s1, e1) = aiRivals(s)
    s = s1
    ev.append(contentsOf: e1)
    s.phase = .settlement
    let (s2, e2) = settle(s)
    s = s2
    for e in e2 { ev.append(.settle(e)) }
    if s.bankrupt != 0 {
        s.score = lostRunScore(s)
        s.phase = .runOver
        ev.append(.runLost("bankrupt"))
        ev.append(.runOver(s.score))
        return (s, ev)
    }
    s.phase = .heatDoj
    let (s3, e3) = heatPhase(s, r: nil)
    ev.append(contentsOf: e3)
    return (s3, ev)
}

private func dispatch(_ state: GameState, _ a: Action) throws(RejectReason) -> (GameState, [Event]) {
    switch a {
    case .chooseEvent(let c):
        return try chooseEvent(state, c)
    case .setStance, .setRetainer, .borrow, .repay:
        if state.financeActions >= state.cfg.financeActionCap { throw .financeCapReached }
        var s: GameState
        var ev: [Event]
        switch a {
        case .setStance(let i, let st): (s, ev) = try setStance(state, i, st)
        case .setRetainer(let o, let on): (s, ev) = try setRetainer(state, o, on)
        case .borrow(let k): (s, ev) = try borrow(state, k)
        case .repay(let k): (s, ev) = try repay(state, k)
        default: preconditionFailure("unreachable")
        }
        s.financeActions += 1
        return (s, ev)
    case .endFinance:
        var s = state
        s.phase = .actions
        return (s, [.financeEnded])
    case .endActions, .advance:
        return runAutoPhases(state)
    case .lobby, .buySeat, .captureOffice, .reinforce, .usePower, .prSpin:
        if state.ap < 1 { throw .noActionPoints }
        var s: GameState
        var ev: [Event]
        switch a {
        case .lobby(let x):
            // Same order as the reference: too small, over cash; then the Swift-only overflow guard.
            if x >= state.cfg.lobbyMin && x <= state.cash && !lobbyFits(x, state) { throw .amountTooLarge }
            (s, ev) = try lobby(state, x)
        case .buySeat(let i): (s, ev) = try buySeat(state, i)
        case .captureOffice(let o): (s, ev) = try capture(state, o)
        case .reinforce(let o): (s, ev) = try reinforce(state, o)
        case .usePower(let o, let t): (s, ev) = try usePower(state, o, target: t)
        case .prSpin: (s, ev) = try prSpin(state)
        default: preconditionFailure("unreachable")
        }
        s.ap -= 1
        return (s, ev)
    }
}

/// Pure reducer. A rejected action returns `state` unchanged and [.rejected(reason)].
public func reduce(_ state: GameState, _ action: Action) -> (GameState, [Event]) {
    if !shapeOK(state) { return rejected(state, .malformedState) }
    if !action.allowed(in: state.phase) { return rejected(state, .wrongPhase) }
    do {
        return try dispatch(state, action)
    } catch {
        return rejected(state, error)
    }
}

/// Reducer entry for an untyped action list (golden lines, UI bridges). Unknown verbs, wrong arity or
/// wrong argument kinds are rejected as malformedAction and leave the state unchanged.
public func reduce(_ state: GameState, raw: [JSONScalar]) -> (GameState, [Event]) {
    guard let a = Action.parse(raw) else { return rejected(state, .malformedAction) }
    return reduce(state, a)
}

/// Replay an action list from a seed. Returns (final state, all events).
public func replay(seed: UInt64, actions: [Action], config: Config = .default, deck: [Int]? = nil) -> (GameState, [Event]) {
    var s = newGame(seed: seed, config: config, deck: deck)
    var log: [Event] = []
    for a in actions {
        let (n, ev) = reduce(s, a)
        s = n
        log.append(contentsOf: ev)
    }
    return (s, log)
}

/// Replay untyped action lists (same rejection behaviour as reduce(_:raw:)).
public func replay(seed: UInt64, rawActions: [[JSONScalar]], config: Config = .default, deck: [Int]? = nil) -> (GameState, [Event]) {
    var s = newGame(seed: seed, config: config, deck: deck)
    var log: [Event] = []
    for a in rawActions {
        let (n, ev) = reduce(s, raw: a)
        s = n
        log.append(contentsOf: ev)
    }
    return (s, log)
}
