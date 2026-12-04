// Legal-actions API and event previews (plan docs/plutocracy-save-and-shell-plan.md §5, milestone V2).
// Additive: no rule behaviour. One source of truth: every verdict is a probe of `reduce` on a copy of the state.
// Integers only; no Foundation.
//
// Secrecy (plan D6): the menus carry only the CURRENT card (`EventMenu.card`, as `currentCard` already does) and
// numbers derived from the visible state. No type here has a deck, deck position, seed or RNG field, and no
// value computed here reads one beyond the current card.

/// The verdict of `reduce` for one concrete action in one state.
public enum Availability: Sendable, Equatable {
    case available
    case unavailable(RejectReason)

    public var isAvailable: Bool {
        if case .available = self { return true }
        return false
    }
}

/// `reduce(s, a)` verdict: `.available` iff the action is accepted, else the rejection reason.
public func availability(_ s: GameState, _ a: Action) -> Availability {
    let (_, events) = reduce(s, a)
    if let first = events.first, case .rejected(let r) = first { return .unavailable(r) }
    return .available
}

/// A verb with an amount. `range` is non-nil exactly when `availability` is `.available`; both ends are accepted
/// by `reduce`, one below `lo` and one above `hi` are rejected. When unavailable, `availability` carries the
/// reason `reduce` gives for the lowest amount (as play.py probes ("borrow", 1)).
public struct RangedOption: Sendable, Equatable {
    public let availability: Availability
    public let range: ClosedRange<Int>?
}

/// What an event option would change right now, taken from `reduce(chooseEvent)` on a copy (never hand-computed).
public struct FirmTimedMod: Sendable, Equatable {
    public let firm: Int
    public let boost: Int
    public let boostTimer: Int
    public let eventMod: Int
    public let eventModTimer: Int
}

public struct OptionDelta: Sendable, Equatable {
    public let cash: Int           // net change, cost and gains together
    public let influence: Int
    public let heat: Int
    public let loyaltyTotal: Int   // sum over offices
    public let growthBp: Int?      // new temporary growth value when the option changes it
    public let ltvBp: Int?         // new temporary LTV value when the option changes it
    public let firmMods: [FirmTimedMod]  // firms whose boost/eventMod (or timers) change, with the values after
}

public struct EventOptionInfo: Sendable, Equatable {
    public let choice: String      // "A" or "B"
    public let availability: Availability
    public let cashCost: Int       // price of taking this option (option A of some cards), 0 otherwise
    public let influenceCost: Int
    public let delta: OptionDelta? // nil when the option is not available
}

public struct EventMenu: Sendable, Equatable {
    public let card: Int           // the current card only
    public let name: String
    public let options: [EventOptionInfo]
}

public struct StanceOption: Sendable, Equatable {
    public let firm: Int
    public let stance: Int
    public let isCurrent: Bool
    public let availability: Availability
}

public struct RetainerOption: Sendable, Equatable {
    public let office: Int
    public let isOn: Bool
    public let costPerQuarter: Int
    public let availability: Availability  // of toggling it (setRetainer to !isOn)
}

public struct FinanceMenu: Sendable, Equatable {
    public let actionsLeft: Int
    public let borrow: RangedOption
    public let repay: RangedOption
    public let stances: [StanceOption]     // firm-major, stance 0...2
    public let retainers: [RetainerOption]
    public let endFinance: Availability
}

public struct SeatOption: Sendable, Equatable {
    public let firm: Int
    public let seatNo: Int?          // the next seat (seats + 1); nil when all three are held
    public let price: Int?           // cash charged by reduce; nil when no seat is left
    public let influenceCost: Int    // 0 except for seat 3
    public let controlHeat: Int?     // Heat added when this purchase gives control (seat 2); nil otherwise
    public let availability: Availability
}

public struct CaptureOption: Sendable, Equatable {
    public let office: Int
    public let influenceCost: Int
    public let availability: Availability
}

public struct ReinforceOption: Sendable, Equatable {
    public let office: Int
    public let cost: Int
    public let gain: Int             // Loyalty actually gained now (0 when the office is not held)
    public let availability: Availability
}

public struct TargetOption: Sendable, Equatable {
    public let firm: Int
    public let availability: Availability
}

public struct PowerOption: Sendable, Equatable {
    public let office: Int
    public let availability: Availability  // for the Regulator audit: available when any target is
    public let cashCost: Int
    public let cashGain: Int
    public let heatDelta: Int?             // actual Heat change now (clamped at 0); nil when unknown/none
    public let usesLeft: Int?              // nil when uncapped
}

public struct PRSpinOption: Sendable, Equatable {
    public let cost: Int
    public let heatDelta: Int              // actual Heat change now, <= 0
    public let availability: Availability
}

public struct ActionsMenu: Sendable, Equatable {
    public let ap: Int
    public let lobby: RangedOption         // lobbyMin ... cash; Influence gain is the public `lobbyDI(x, heat, cfg)`
    public let seats: [SeatOption]         // one per firm
    public let captures: [CaptureOption]   // one per office
    public let reinforce: [ReinforceOption]
    public let audit: PowerOption          // Regulator (office 0)
    public let auditTargets: [TargetOption]
    public let quash: PowerOption          // Attorney General (office 1)
    public let subsidy: PowerOption        // Senate Chair (office 2)
    public let prSpin: PRSpinOption
    public let advance: Availability
}

/// Menus for the current phase; only that phase's menu is non-nil.
public struct LegalActions: Sendable, Equatable {
    public let phase: Phase
    public let event: EventMenu?
    public let finance: FinanceMenu?
    public let actions: ActionsMenu?
}

private func shapeOK(_ s: GameState) -> Bool {
    let c = s.cfg
    return s.firms.count == nFirms && s.offices.count == nOffices && s.deck.count == 12
        && c.baseShare.count == nFirms && c.baseMargin.count == nFirms
        && c.captureCost.count == nOffices && c.retainer.count == nOffices
        && c.powerCap.count == nOffices && c.quashHeat.count == nOffices
}

private func ranged(_ s: GameState, lo: Int, hi: Int, probe: Action) -> RangedOption {
    let av = availability(s, probe)
    if av.isAvailable && lo <= hi { return RangedOption(availability: av, range: lo...hi) }
    return RangedOption(availability: av, range: nil)
}

private func eventDelta(_ pre: GameState, _ post: GameState) -> OptionDelta {
    var loyalty = 0
    var i = 0
    while i < pre.offices.count {
        loyalty += post.offices[i].loyalty - pre.offices[i].loyalty
        i += 1
    }
    var mods: [FirmTimedMod] = []
    i = 0
    while i < pre.firms.count {
        let a = pre.firms[i]
        let b = post.firms[i]
        if a.boost != b.boost || a.boostTimer != b.boostTimer || a.eventMod != b.eventMod
            || a.eventModTimer != b.eventModTimer {
            mods.append(FirmTimedMod(firm: i, boost: b.boost, boostTimer: b.boostTimer, eventMod: b.eventMod,
                                     eventModTimer: b.eventModTimer))
        }
        i += 1
    }
    return OptionDelta(cash: post.cash - pre.cash, influence: post.influence - pre.influence,
                       heat: post.heat - pre.heat, loyaltyTotal: loyalty,
                       growthBp: post.growthBp != pre.growthBp ? post.growthBp : nil,
                       ltvBp: post.ltvBp != pre.ltvBp ? post.ltvBp : nil, firmMods: mods)
}

private func eventMenu(_ s: GameState) -> EventMenu? {
    var probe = s
    if probe.q == 0 { probe.q = 1 }
    guard let card = currentCard(probe) else { return nil }
    var options: [EventOptionInfo] = []
    let choices: [EventChoice] = card == 12 ? [.a] : [.a, .b]
    for ch in choices {
        let av = availability(s, .chooseEvent(ch.rawValue))
        var delta: OptionDelta? = nil
        if av.isAvailable {
            let (post, _) = reduce(s, .chooseEvent(ch.rawValue))
            delta = eventDelta(s, post)
        }
        let price = (ch == .a && !s.cfg.calibration) ? eventCost(s, card) : (cash: 0, influence: 0)
        options.append(EventOptionInfo(choice: ch.rawValue, availability: av, cashCost: price.cash,
                                       influenceCost: price.influence, delta: delta))
    }
    return EventMenu(card: card, name: eventCardNames[card - 1], options: options)
}

private func financeMenu(_ s: GameState) -> FinanceMenu {
    let cfg = s.cfg
    var stances: [StanceOption] = []
    var f = 0
    while f < nFirms {
        var st = 0
        while st < 3 {
            stances.append(StanceOption(firm: f, stance: st, isCurrent: s.firms[f].stance == st,
                                        availability: availability(s, .setStance(firm: f, stance: st))))
            st += 1
        }
        f += 1
    }
    var retainers: [RetainerOption] = []
    var o = 0
    while o < nOffices {
        let on = s.offices[o].retainerOn != 0
        retainers.append(RetainerOption(office: o, isOn: on, costPerQuarter: cfg.retainer[o],
                                        availability: availability(s, .setRetainer(office: o, on: !on))))
        o += 1
    }
    return FinanceMenu(
        actionsLeft: max(0, cfg.financeActionCap - s.financeActions),
        borrow: ranged(s, lo: 1, hi: max(0, dMax(s) - s.debt), probe: .borrow(1)),
        repay: ranged(s, lo: 1, hi: min(s.cash, s.debt), probe: .repay(1)),
        stances: stances, retainers: retainers, endFinance: availability(s, .endFinance))
}

private func usesLeft(_ s: GameState, _ o: Int) -> Int? {
    let cap = s.cfg.powerCap[o]
    return cap == 0 ? nil : max(0, cap - s.offices[o].uses)
}

private func actionsMenu(_ s: GameState) -> ActionsMenu {
    let cfg = s.cfg
    var seats: [SeatOption] = []
    var i = 0
    while i < nFirms {
        let fm = s.firms[i]
        let av = availability(s, .buySeat(firm: i))
        if fm.seats >= 3 {
            seats.append(SeatOption(firm: i, seatNo: nil, price: nil, influenceCost: 0, controlHeat: nil,
                                    availability: av))
        } else {
            let n = fm.seats + 1
            let price = seatPrice(max(fm.v, fm.fund), n, s.heat, fm.auditTimer > 0, cfg)
            let heat: Int? = n == 2 ? (fm.everDivested != 0 ? cfg.seat2HeatRedivest : cfg.seat2Heat) : nil
            seats.append(SeatOption(firm: i, seatNo: n, price: price, influenceCost: n == 3 ? cfg.seat3Influence : 0,
                                    controlHeat: heat, availability: av))
        }
        i += 1
    }
    var captures: [CaptureOption] = []
    var reinforce: [ReinforceOption] = []
    var o = 0
    while o < nOffices {
        captures.append(CaptureOption(office: o, influenceCost: cfg.captureCost[o],
                                      availability: availability(s, .captureOffice(o))))
        let held = s.offices[o].held != 0
        let gain = held ? min(cfg.loyaltyCap, s.offices[o].loyalty + cfg.reinforceGain) - s.offices[o].loyalty : 0
        reinforce.append(ReinforceOption(office: o, cost: cfg.reinforceCost, gain: gain,
                                         availability: availability(s, .reinforce(o))))
        o += 1
    }
    var targets: [TargetOption] = []
    var anyTarget: Availability? = nil
    var first: Availability? = nil
    i = 0
    while i < nFirms {
        let av = availability(s, .usePower(office: officeRegulator, target: i))
        targets.append(TargetOption(firm: i, availability: av))
        if first == nil { first = av }
        if av.isAvailable && anyTarget == nil { anyTarget = av }
        i += 1
    }
    let audit = PowerOption(office: officeRegulator, availability: anyTarget ?? first ?? .available, cashCost: 0,
                            cashGain: 0, heatDelta: cfg.auditHeat, usesLeft: usesLeft(s, officeRegulator))
    var quashLeft = max(0, cfg.quashHeat.count - s.quashUses)
    if let cap = usesLeft(s, officeAttorneyGeneral) { quashLeft = min(quashLeft, cap) }
    var quashHeat: Int? = nil
    if let amount = quashAmount(s.quashUses + 1, cfg) { quashHeat = 0 - min(s.heat, amount) }
    let quash = PowerOption(office: officeAttorneyGeneral,
                            availability: availability(s, .usePower(office: officeAttorneyGeneral, target: nil)),
                            cashCost: cfg.quashCost, cashGain: 0, heatDelta: quashHeat, usesLeft: quashLeft)
    let subsidy = PowerOption(office: officeSenate,
                              availability: availability(s, .usePower(office: officeSenate, target: nil)),
                              cashCost: 0, cashGain: cfg.subsidyCash, heatDelta: cfg.subsidyHeat,
                              usesLeft: usesLeft(s, officeSenate))
    var prior = 0
    for k in s.prLog where k >= s.q - 4 && k < s.q { prior += 1 }
    let pr = PRSpinOption(cost: cfg.prCost, heatDelta: 0 - min(s.heat, prAmount(prior, cfg)),
                          availability: availability(s, .prSpin))
    return ActionsMenu(
        ap: s.ap,
        lobby: ranged(s, lo: cfg.lobbyMin, hi: s.cash, probe: .lobby(cfg.lobbyMin)),
        seats: seats, captures: captures, reinforce: reinforce, audit: audit, auditTargets: targets,
        quash: quash, subsidy: subsidy, prSpin: pr, advance: availability(s, .advance))
}

/// Everything the UI may offer in the current phase. Pure; cost is a few dozen `reduce` probes.
public func legalActions(_ s: GameState) -> LegalActions {
    guard shapeOK(s) else { return LegalActions(phase: s.phase, event: nil, finance: nil, actions: nil) }
    switch s.phase {
    case .event: return LegalActions(phase: s.phase, event: eventMenu(s), finance: nil, actions: nil)
    case .finance: return LegalActions(phase: s.phase, event: nil, finance: financeMenu(s), actions: nil)
    case .actions: return LegalActions(phase: s.phase, event: nil, finance: nil, actions: actionsMenu(s))
    case .aiRivals, .settlement, .heatDoj, .runOver:
        return LegalActions(phase: s.phase, event: nil, finance: nil, actions: nil)
    }
}

extension GameSession {
    /// Menus for the session's current state.
    public var legal: LegalActions { legalActions(state) }
}
