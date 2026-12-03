// Political offices, lobby and PR (spec v2 sections 6.2 counter-lobby, 6.7). Mirrors tools/mve_ref/offices.py.
// Integers only. Every action function validates first and throws RejectReason on an illegal call (the
// input is a value and is never touched), otherwise returns (new state, events). AP is charged by the engine.
//
// Preconditions the S7 reducer must still enforce (not validated here; Swift traps where Python raises):
//  - firms.count == nFirms, offices.count == nOffices, cfg arrays of matching length.
//  - Balances stay inside the spec bound (|cash| well below 9e14) so lobby's x * coef products fit in Int64.
//  - Indices passed as Int are range-checked HERE (badOffice / badTarget), so no trap on hostile ints.
//  - AP, phase and finance-cap checks are the engine's job and come before these calls.

public let officeRegulator = 0
public let officeAttorneyGeneral = 1
public let officeSenate = 2

/// Rejection reasons. Raw strings equal the reference's `Rejected.reason` (and the S7 `.rejected` payload).
/// S7 extends this enum with the engine-level reasons (wrongPhase, financeCapReached, ...).
public enum RejectReason: String, Error, Sendable, Equatable {
    case badOffice
    case officeAlreadyHeld
    case recaptureBlocked
    case insufficientInfluence
    case officeNotHeld
    case insufficientCash
    case lobbyTooSmall
    case prUsedThisQuarter
    case powerUsedThisQuarter
    case powerCapReached
    case badTarget
    case targetControlled
    // Engine-level reasons (S7). Raw strings equal tools/mve_ref/engine.py.
    case malformedAction
    case wrongPhase
    case choiceNotOffered
    case badFirm
    case badStance
    case firmNotControlled
    case borrowOutOfRange
    case repayOutOfRange
    case allSeatsHeld
    case divestLock
    case noActionPoints
    case financeCapReached
    // Swift-only guards (the reference has no equivalent: it would raise or use big integers).
    case malformedState  // state arrays/deck/card do not have the shape the rules need
    case amountTooLarge  // a lobby spend whose product would overflow Int64
}

private func checkOffice(_ o: Int) throws(RejectReason) {
    if o < 0 || o >= nOffices { throw .badOffice }
}

/// Spec 6.7 capture: spends Influence, Loyalty = loyaltyStart. Blocked while the recapture cooldown runs.
public func capture(_ state: GameState, _ o: Int) throws(RejectReason) -> (GameState, [Event]) {
    try checkOffice(o)
    let cfg = state.cfg
    if state.offices[o].held != 0 { throw .officeAlreadyHeld }
    if state.offices[o].cooldown > 0 { throw .recaptureBlocked }
    if state.influence < cfg.captureCost[o] { throw .insufficientInfluence }
    var s = state
    s.influence -= cfg.captureCost[o]
    s.offices[o].held = 1
    s.offices[o].loyalty = cfg.loyaltyStart
    return (s, [.officeCaptured(o)])
}

/// +reinforceGain Loyalty for reinforceCost, capped at loyaltyCap.
public func reinforce(_ state: GameState, _ o: Int) throws(RejectReason) -> (GameState, [Event]) {
    try checkOffice(o)
    let cfg = state.cfg
    if state.offices[o].held == 0 { throw .officeNotHeld }
    if state.cash < cfg.reinforceCost { throw .insufficientCash }
    var s = state
    s.cash -= cfg.reinforceCost
    s.offices[o].loyalty = min(cfg.loyaltyCap, s.offices[o].loyalty + cfg.reinforceGain)
    return (s, [.reinforced(office: o, loyalty: s.offices[o].loyalty)])
}

/// A11: a toggle, allowed for an office not held (pre-arm); paid only while held.
public func setRetainer(_ state: GameState, _ o: Int, _ on: Bool) throws(RejectReason) -> (GameState, [Event]) {
    try checkOffice(o)
    var s = state
    s.offices[o].retainerOn = on ? 1 : 0
    return (s, [.retainerSet(office: o, on: s.offices[o].retainerOn)])
}

/// Spend x (lobbyMin <= x <= cash); Influence += lobbyDI(x, heat), capped at influenceCap.
public func lobby(_ state: GameState, _ x: Int) throws(RejectReason) -> (GameState, [Event]) {
    let cfg = state.cfg
    if x < cfg.lobbyMin { throw .lobbyTooSmall }
    if x > state.cash { throw .insufficientCash }
    var s = state
    let di = lobbyDI(x, s.heat, cfg)
    s.cash -= x
    s.influence = min(cfg.influenceCap, s.influence + di)
    return (s, [.lobby(spent: x, influence: di)])
}

/// A10: at most one use per quarter. u = uses in the previous 4 quarters (q-4 ..< q).
public func prSpin(_ state: GameState) throws(RejectReason) -> (GameState, [Event]) {
    let cfg = state.cfg
    if state.cash < cfg.prCost { throw .insufficientCash }
    if state.prLog.contains(state.q) { throw .prUsedThisQuarter }
    var s = state
    var u = 0
    for k in s.prLog where k >= s.q - 4 && k < s.q { u += 1 }
    let amount = prAmount(u, cfg)
    s.cash -= cfg.prCost
    s.heat = max(0, s.heat - amount)
    s.prLog.append(s.q)
    return (s, [.prSpin(amount)])
}

/// Active power, at most once per office per quarter. `target` is used only by the Regulator audit
/// (A8: must be a firm index 0...3 that is not player-controlled; nil is badTarget).
public func usePower(_ state: GameState, _ o: Int, target: Int? = nil) throws(RejectReason) -> (GameState, [Event]) {
    try checkOffice(o)
    let cfg = state.cfg
    if state.offices[o].held == 0 { throw .officeNotHeld }
    if state.offices[o].usedThisQ != 0 { throw .powerUsedThisQuarter }
    let cap = cfg.powerCap[o]
    if cap != 0 && state.offices[o].uses >= cap { throw .powerCapReached }
    var s: GameState
    let ev: Event
    if o == officeRegulator {
        guard let t = target, t >= 0, t < nFirms else { throw .badTarget }
        if state.firms[t].seats >= 2 { throw .targetControlled }
        s = state
        s.heat += cfg.auditHeat
        s.firms[t].auditTimer = cfg.auditTimer
        ev = .targetedAudit(t)
    } else if o == officeAttorneyGeneral {
        if state.cash < cfg.quashCost { throw .insufficientCash }
        guard let amount = quashAmount(state.quashUses + 1, cfg) else { throw .powerCapReached }
        s = state
        s.cash -= cfg.quashCost
        s.heat = max(0, s.heat - amount)
        s.quashUses += 1
        ev = .quashProbe(amount)
    } else {
        s = state
        s.cash += cfg.subsidyCash
        s.heat += cfg.subsidyHeat
        s.subsidyUses += 1
        ev = .emergencySubsidy(cfg.subsidyCash)
    }
    s.offices[o].uses += 1
    s.offices[o].usedThisQ = 1
    return (s, [ev])
}

/// Spec 6.2 / 6.7 AI phase. C4 hits the held office with the highest capture cost for -counterLobbyLoyalty
/// when the last-settlement controlled share is above counterLobbyShareAbove. A9: only while C4 is not
/// player-controlled. Not blocked by a paid retainer; stacks with decay. No-op under cfg.calibration.
public func counterLobby(_ state: GameState) -> (GameState, [Event]) {
    let cfg = state.cfg
    if cfg.calibration { return (state, []) }
    if state.firms[3].seats >= 2 || state.sCtrlLast <= cfg.counterLobbyShareAbove { return (state, []) }
    var target: Int? = nil
    for i in 0..<state.offices.count where state.offices[i].held != 0 {
        if let t = target {
            if cfg.captureCost[i] > cfg.captureCost[t] { target = i }
        } else {
            target = i
        }
    }
    guard let t = target else { return (state, []) }
    var s = state
    s.offices[t].loyalty = max(0, s.offices[t].loyalty - cfg.counterLobbyLoyalty)
    return (s, [.counterLobby(office: t, loyalty: s.offices[t].loyalty)])
}

/// Heat phase step 2: -loyaltyDecay Loyalty on each held office whose retainer was not paid, then lose any
/// held office below loyaltyLoseBelow (cooldown set; not decremented in the same Heat phase, A1).
/// Returns (state, events, indices of offices lost).
public func loyaltyDecayAndLoss(_ state: GameState) -> (GameState, [Event], [Int]) {
    var s = state
    let cfg = s.cfg
    var ev: [Event] = []
    var lost: [Int] = []
    for i in 0..<s.offices.count where s.offices[i].held != 0 && s.offices[i].paid == 0 {
        s.offices[i].loyalty = max(0, s.offices[i].loyalty - cfg.loyaltyDecay)
    }
    for i in 0..<s.offices.count where s.offices[i].held != 0 && s.offices[i].loyalty < cfg.loyaltyLoseBelow {
        s.offices[i].held = 0
        s.offices[i].loyalty = 0
        s.offices[i].paid = 0
        s.offices[i].cooldown = cfg.recaptureCooldown
        lost.append(i)
        ev.append(.officeLost(i))
    }
    return (s, ev, lost)
}

/// +1 tenure on every held office.
public func tenureTick(_ state: GameState) -> GameState {
    var s = state
    for i in 0..<s.offices.count where s.offices[i].held != 0 { s.offices[i].tenure += 1 }
    return s
}
