// Event deck (spec v2 section 6.9; plan A12-A14) and the shared game-event enum.
// Mirrors tools/mve_ref/events.py. Integers only; resolve uses no RNG.
//
// Quarter-scoped fields written here (growthBp, ltvBp, boost, eventMod and their timers) are read by
// settle(); resetting growthBp/ltvBp and expiring boost/eventMod is the Heat phase's job (decrementTimers).
//
// Preconditions (Swift traps where Python raises; the S7 reducer validates first):
//  - card in 1...12 (eventCards).
//  - resolveEvent: choice must be in eventOptions(state, card), except card 12 where any choice is mapped to A
//    (the reference maps a non-choice card to chooseEvent(A)).
//  - firms.count == nFirms, offices.count == nOffices.
//  - eventLog stays [Int] and is never written: the reference declares event_log but nothing ever appends to
//    it (grep tools/mve_ref), so its canonical form is always [] and the S2 fixtures stay byte-equal. The
//    deck cursor deckPos is likewise never advanced; the current card is deck[max(q,1)-1].

public enum EventChoice: String, Sendable, Equatable {
    case a = "A"
    case b = "B"
}

/// Names of the 12 cards (index card-1), spec 6.9.
public let eventCardNames: [String] = [
    "Whistleblower Leak", "AI Compute Boom", "Midterm Election Cycle", "Credit Crunch",
    "Senate Antitrust Hearing", "Offshore IP Loophole", "Data Center Power Shortage",
    "Investigative Profile", "Unionization Drive", "Sovereign Wealth Co-Investment",
    "Rival Outage Crisis", "Macro Soft Patch",
]

/// Log/UI events. Not hash-relevant; `tag` renders the same text as the reference-fixture renderer.
public enum Event: Sendable, Equatable {
    case event(card: Int, choice: EventChoice)
    case officeCaptured(Int)
    case reinforced(office: Int, loyalty: Int)
    case retainerSet(office: Int, on: Int)
    case lobby(spent: Int, influence: Int)
    case prSpin(Int)
    case targetedAudit(Int)
    case quashProbe(Int)
    case emergencySubsidy(Int)
    case counterLobby(office: Int, loyalty: Int)
    case officeLost(Int)
    case heatUpdated(Int)
    case dojRoll(p: Int, roll: Int, hit: Bool)
    case divestiture(firm: Int, seatNo: Int, proceeds: Int)
    case runLost(String)
    case runOver(Int)
    case settle(SettleEvent)
    // Engine events (S7)
    case eventDrawn(card: Int, choice: EventChoice)
    case stanceSet(firm: Int, stance: Int)
    case borrowed(Int)
    case repaid(Int)
    case financeEnded
    case seatBought(firm: Int, seatNo: Int, price: Int)
    case controlGained(Int)
    case rejected(RejectReason)

    /// "name:arg,arg" text (bools as true/false); settlement events use the sweep/sold forms.
    public var tag: String {
        switch self {
        case .event(let c, let ch): return "event:\(c),\(ch.rawValue)"
        case .officeCaptured(let o): return "officeCaptured:\(o)"
        case .reinforced(let o, let l): return "reinforced:\(o),\(l)"
        case .retainerSet(let o, let on): return "retainerSet:\(o),\(on)"
        case .lobby(let x, let di): return "lobby:\(x),\(di)"
        case .prSpin(let a): return "prSpin:\(a)"
        case .targetedAudit(let t): return "targetedAudit:\(t)"
        case .quashProbe(let a): return "quashProbe:\(a)"
        case .emergencySubsidy(let c): return "emergencySubsidy:\(c)"
        case .counterLobby(let o, let l): return "counterLobby:\(o),\(l)"
        case .officeLost(let o): return "officeLost:\(o)"
        case .heatUpdated(let h): return "heatUpdated:\(h)"
        case .dojRoll(let p, let r, let h): return "dojRoll:\(p),\(r),\(h)"
        case .divestiture(let f, let n, let p): return "divestiture:\(f),\(n),\(p)"
        case .runLost(let r): return "runLost:\(r)"
        case .runOver(let s): return "runOver:\(s)"
        case .settle(let e): return e.tag
        case .eventDrawn(let c, let ch): return "eventDrawn:\(c),\(ch.rawValue)"
        case .stanceSet(let f, let st): return "stanceSet:\(f),\(st)"
        case .borrowed(let k): return "borrowed:\(k)"
        case .repaid(let k): return "repaid:\(k)"
        case .financeEnded: return "financeEnded"
        case .seatBought(let f, let n, let p): return "seatBought:\(f),\(n),\(p)"
        case .controlGained(let f): return "controlGained:\(f)"
        case .rejected(let r): return "rejected:\(r.rawValue)"
        }
    }
}

extension SettleEvent {
    public var tag: String {
        switch self {
        case .sharesUpdated(let a): return "sharesUpdated:" + a.map { String($0) }.joined(separator: ",")
        case .marginCallSweep(let p): return "sweep:\(p)"
        case .marginCallSold(let f, let n, let p): return "sold:\(f),\(n),\(p)"
        case .bankruptcy: return "bankruptcy"
        }
    }
}

/// Cost of option A: (cash, influence). card in 1...12.
public func eventCost(_ state: GameState, _ card: Int) -> (cash: Int, influence: Int) {
    precondition(card >= 1 && card <= 12, "unknown card")
    switch card {
    case 1, 2: return (4000, 0)
    case 3: return (5000, 0)
    case 4: return (bp(state.debt, 500), 0)
    case 5: return (0, 10)
    case 7, 8: return (3000, 0)
    default: return (0, 0)
    }
}

/// Offered choices: card 12 is a single non-choice (A); otherwise [A, B] when A is affordable, else [B].
public func eventOptions(_ state: GameState, _ card: Int) -> [EventChoice] {
    precondition(card >= 1 && card <= 12, "unknown card")
    if card == 12 { return [.a] }
    let c = eventCost(state, card)
    if c.cash > state.cash || c.influence > state.influence { return [.b] }
    return [.a, .b]
}

private func addHeat(_ s: inout GameState, _ n: Int) {
    s.heat = max(0, s.heat + n)
}

private func addBoost(_ f: inout Firm, _ amount: Int) {
    f.boost = f.boostTimer > 0 ? f.boost + amount : amount
    f.boostTimer = max(f.boostTimer, 1)
}

private func addMod(_ f: inout Firm, _ amount: Int, _ timer: Int) {
    f.eventMod = f.eventModTimer > 0 ? f.eventMod + amount : amount
    f.eventModTimer = max(f.eventModTimer, timer)
}

/// Apply card `card` with `choice`. Returns the new state and [.event(card, choice)] (choice after the
/// card-12 mapping). Input is a value, never mutated. See the file header for preconditions.
public func resolveEvent(_ state: GameState, card: Int, choice requested: EventChoice) -> (GameState, [Event]) {
    precondition(card >= 1 && card <= 12, "unknown card")
    let choice: EventChoice = card == 12 ? .a : requested
    precondition(eventOptions(state, card).contains(choice), "choice not offered")
    var s = state
    let a = choice == .a
    var ctrl: [Int] = []  // controlled firms, resolved at event time (A12)
    for (i, f) in s.firms.enumerated() where f.seats >= 2 { ctrl.append(i) }
    let cost = eventCost(s, card)
    if a {
        s.cash -= cost.cash
        s.influence -= cost.influence
    }
    switch card {
    case 1:
        if !a { addHeat(&s, 10) }
    case 2:
        s.growthBp = 700
        s.growthTimer = 1
        if a { for i in ctrl { addBoost(&s.firms[i], 1000) } }
    case 3:
        if a {
            s.influence = min(100, s.influence + 12)  // Influence cap 100 (spec 6.1)
            addHeat(&s, 3)
        } else {
            for i in 0..<s.offices.count where s.offices[i].held != 0 {
                s.offices[i].loyalty = max(0, s.offices[i].loyalty - 10)
            }
        }
    case 4:
        if !a {
            s.ltvBp = 3500
            s.ltvTimer = 1
        }
    case 5:
        if !a { addHeat(&s, 8) }
    case 6:
        if a {
            s.cash += 6000
            addHeat(&s, 8)
        } else {
            addHeat(&s, -2)
        }
    case 7:
        for i in 0..<s.firms.count {
            if a && s.firms[i].seats >= 2 { continue }
            addMod(&s.firms[i], -300, 1)
        }
    case 8:
        if !a {
            addHeat(&s, 6)
            s.influence = max(0, s.influence - 5)
        }
    case 9:
        if a {
            for i in ctrl { addMod(&s.firms[i], -200, 2) }
        } else {
            addHeat(&s, 7)
        }
    case 10:
        if a {
            s.cash += 8000
            addHeat(&s, 5)
        }
    case 11:
        var target: Int? = nil
        for (i, f) in s.firms.enumerated() where f.seats < 2 {
            if let t = target {
                if f.share > s.firms[t].share { target = i }
            } else {
                target = i
            }
        }
        if let t = target { addBoost(&s.firms[t], -2000) }
        if a {
            for i in ctrl { addBoost(&s.firms[i], 1000) }
            addHeat(&s, 4)
        }
    default:  // 12
        s.growthBp = 0
        s.growthTimer = 1
    }
    return (s, [.event(card: card, choice: choice)])
}
