// Heat and DOJ phase (spec v2 sections 6.8, 6.10 step 6, 6.11). Mirrors tools/mve_ref/heat.py. Integers only.
//
// Preconditions the S7 reducer must still enforce (Swift traps where Python raises):
//  - heatPhase is only called from phase heatDoj, after a non-bankrupt settlement (bankruptcy short-cuts the
//    Heat phase with no DOJ draw, A3). heatPhase itself neither checks nor sets phase beyond its outputs.
//  - firms.count == nFirms, offices.count == nOffices, cfg arrays of matching length.
//  - heatPhase may run marginCallLoop, which traps if its 25-iteration bound is exceeded.
//  - q is the current quarter (1...cfg.quarters); the run ends when q >= cfg.quarters.

public func controlledShare(_ state: GameState) -> Int {
    var t = 0
    for f in state.firms where f.seats >= 2 { t += f.share }
    return t
}

/// Spec 6.11 score formula on the state as it stands: cash + sum tdiv(v*seats, 3) - debt
/// + tenureScore * officeTenure - heatScoreWeight * heat.
public func positionScore(_ state: GameState) -> Int {
    let cfg = state.cfg
    var equity = 0
    for f in state.firms { equity += tdiv(f.v * f.seats, 3) }
    var tenure = 0
    for o in state.offices { tenure += o.tenure }
    return state.cash + equity - state.debt + cfg.tenureScore * tenure - cfg.heatScoreWeight * state.heat
}

/// Spec 6.11 (PO rule): a lost run scores min(0, S), S evaluated at the moment of loss.
public func lostRunScore(_ state: GameState) -> Int {
    min(0, positionScore(state))
}

/// Spec 6.11. Surviving run: S. Lost run (bankrupt or indicted): min(0, S).
public func finalScore(_ state: GameState) -> Int {
    if state.bankrupt != 0 || state.indicted != 0 { return lostRunScore(state) }
    return positionScore(state)
}

private func pickDivestFirm(_ state: GameState) -> Int? {
    var held: [Int] = []
    var minority: [Int] = []
    for (i, f) in state.firms.enumerated() {
        if f.seats >= 2 { held.append(i) } else if f.seats == 1 { minority.append(i) }
    }
    let pool = held.isEmpty ? minority : held
    guard var best = pool.first else { return nil }
    for i in pool.dropFirst() where state.firms[i].v > state.firms[best].v {  // strict: lowest index wins ties
        best = i
    }
    return best
}

/// Spec 6.8 Divestiture. Returns (state, events, firm index or nil). A6: no seats, no effect.
public func divest(_ state: GameState) -> (GameState, [Event], Int?) {
    guard let i = pickDivestFirm(state) else { return (state, [], nil) }
    var s = state
    let cfg = s.cfg
    let seatNo = s.firms[i].seats
    let proceeds = bp(tdiv(s.firms[i].v, 3), cfg.divestProceedsBp)
    s.firms[i].seats -= 1
    let toDebt = min(proceeds, s.debt)
    s.debt -= toDebt
    s.cash += proceeds - toDebt
    s.heat = max(0, s.heat - cfg.divestHeat)
    s.firms[i].divestLock = cfg.divestLock
    s.firms[i].everDivested = 1
    return (s, [.divestiture(firm: i, seatNo: seatNo, proceeds: proceeds)], i)
}

/// Spec 6.10 step 6.6 with A1: timers set during this Heat phase are not decremented now (skipFirms for
/// divestLock, skipOffices for cooldown). Quarter-scoped overrides are cleared once their timer is spent.
public func decrementTimers(_ state: GameState, skipFirms: [Int] = [], skipOffices: [Int] = []) -> GameState {
    var s = state
    let cfg = s.cfg
    for i in 0..<s.firms.count {
        if s.firms[i].auditTimer > 0 { s.firms[i].auditTimer -= 1 }
        if s.firms[i].defenseTimer > 0 { s.firms[i].defenseTimer -= 1 }
        if s.firms[i].divestLock > 0 && !skipFirms.contains(i) { s.firms[i].divestLock -= 1 }
        if s.firms[i].eventModTimer > 0 { s.firms[i].eventModTimer -= 1 }
        if s.firms[i].eventModTimer == 0 { s.firms[i].eventMod = 0 }
        if s.firms[i].boostTimer > 0 { s.firms[i].boostTimer -= 1 }
        if s.firms[i].boostTimer == 0 { s.firms[i].boost = 0 }
    }
    for i in 0..<s.offices.count {
        if s.offices[i].cooldown > 0 && !skipOffices.contains(i) { s.offices[i].cooldown -= 1 }
        s.offices[i].usedThisQ = 0
    }
    if s.growthTimer > 0 { s.growthTimer -= 1 }
    if s.growthTimer == 0 { s.growthBp = cfg.growthBp }
    if s.ltvTimer > 0 { s.ltvTimer -= 1 }
    if s.ltvTimer == 0 { s.ltvBp = 0 }
    return s
}

private func lose(_ state: GameState, _ events: [Event], _ reason: String) -> (GameState, [Event]) {
    var s = state
    var ev = events
    s.score = lostRunScore(s)
    s.phase = .runOver
    ev.append(.runLost(reason))
    ev.append(.runOver(s.score))
    return (s, ev)
}

/// Spec 6.10 step 6 in order. `r` is an injectable DOJ roll in 0..<10000 (nil: one bounded(10000) draw from
/// the state RNG, A3). An injected r is not range-checked (the reference does not either) and leaves the RNG
/// untouched. Returns (state, events).
public func heatPhase(_ state: GameState, r injected: Int? = nil) -> (GameState, [Event]) {
    var s = state
    let cfg = s.cfg
    var ev: [Event] = []

    // 1. Heat update
    let excess = monopolyExcess(controlledShare(s), cfg)
    var stanceH = 0
    for f in s.firms where f.seats >= 2 {
        if f.stance == stancePredatory {
            stanceH += cfg.heatPredatory
        } else if f.stance == stanceGouge {
            stanceH += cfg.heatGouge
        }
    }
    let cooling = cfg.coolingBase + (s.offices[officeRegulator].held != 0 ? cfg.coolingRegulator : 0)
    s.heat = max(0, s.heat + excess + stanceH - cooling)
    ev.append(.heatUpdated(s.heat))

    // 2. Loyalty decay, then office loss
    let (s2, lev, lost) = loyaltyDecayAndLoss(s)
    s = s2
    ev.append(contentsOf: lev)

    // 3. Indictment (before the DOJ draw; no draw)
    if s.heat >= cfg.indictHeat {
        s.indicted = 1
        return lose(s, ev, "indicted")
    }

    // 4. DOJ draw and possible Divestiture
    let p = dojP(s.heat, s.offices[officeAttorneyGeneral].held != 0, cfg)
    let roll: Int
    if let r = injected {
        roll = r
    } else {
        var rng = SplitMix64(state: s.rngState)
        roll = Int(rng.bounded(10000))
        s.rngState = rng.state
    }
    s.dojRolls += 1
    let hit = roll < p
    ev.append(.dojRoll(p: p, roll: roll, hit: hit))
    var skipFirms: [Int] = []
    if hit {
        let (s3, dev, i) = divest(s)
        s = s3
        ev.append(contentsOf: dev)
        if let i = i {
            skipFirms = [i]
            let (s4, mev, _) = marginCallLoop(s)
            s = s4
            for e in mev { ev.append(.settle(e)) }
            s.sCtrlLast = controlledShare(s)
            if s.bankrupt != 0 { return lose(s, ev, "bankrupt") }
        }
    }

    // 5. Office tenure
    s = tenureTick(s)

    // 6. Timers
    s = decrementTimers(s, skipFirms: skipFirms, skipOffices: lost)

    // 7. Scoring or next quarter
    if s.q >= cfg.quarters {
        s.score = finalScore(s)
        s.phase = .runOver
        ev.append(.runOver(s.score))
    } else {
        s.q += 1
        s.ap = cfg.apPerQuarter
        s.financeActions = 0
        s.phase = .event
    }
    return (s, ev)
}
