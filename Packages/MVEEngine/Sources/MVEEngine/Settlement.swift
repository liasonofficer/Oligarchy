// Settlement (spec v2 sections 6.3, 6.4, 6.6, 6.10 step 5; mirrors tools/mve_ref/settlement.py).
// Integers only. Every function takes its state by value and returns a new one (D3).
//
// Preconditions (Swift traps where Python raises; callers validate):
//  - firms.count == nFirms, offices.count == nOffices, cfg arrays have the matching lengths.
//  - seats are >= 0; updateShares needs a positive total weight (shares >= 0, not all zero).
//  - products stay inside Int64 (bp/Arith trap on overflow, the twin of the reference's int64 guard).

public let maxLoopIterations = 25

public enum SettleEvent: Sendable, Equatable {
    case sharesUpdated([Int])
    case marginCallSweep(Int)
    case marginCallSold(firm: Int, seatNo: Int, proceeds: Int)
    case bankruptcy
}

public func controlled(_ f: Firm) -> Bool { f.seats >= 2 }

public func stanceWeight(_ stance: Int, _ cfg: Config) -> Int {
    if stance == stancePredatory { return cfg.weightPredatory }
    if stance == stanceGouge { return cfg.weightGouge }
    return cfg.weightStandard
}

public func stanceMod(_ stance: Int, _ cfg: Config) -> Int {
    if stance == stancePredatory { return cfg.modPredatoryBp }
    if stance == stanceGouge { return cfg.modGougeBp }
    return 0
}

/// Per-firm spillover (bp, <= 0). A Predatory firm hits every firm not under the same controller.
public func spillover(_ state: GameState) -> [Int] {
    let cfg = state.cfg
    var out: [Int] = []
    for j in 0..<state.firms.count {
        var total = 0
        for i in 0..<state.firms.count {
            if i == j || state.firms[i].stance != stancePredatory { continue }
            if controlled(state.firms[i]) && controlled(state.firms[j]) { continue }
            total += cfg.spillPredatoryBp
        }
        out.append(max(total, cfg.spillCapBp))
    }
    return out
}

/// Spec 6.10 step 5.2: compute M_i for every firm and store it in firm.margin.
public func modifiers(_ state: GameState) -> GameState {
    var s = state
    let cfg = s.cfg
    let spill = spillover(s)
    var nCtrl = 0
    for f in s.firms where controlled(f) { nCtrl += 1 }
    let senate = s.offices[2].held != 0
    for i in 0..<s.firms.count {
        var m = cfg.baseMargin[i] + stanceMod(s.firms[i].stance, cfg) + spill[i]
        if controlled(s.firms[i]) {
            if senate { m += cfg.senateMarginBp }
            m += cfg.synergyBp * (nCtrl - 1) + cfg.conglomerateBp * max(0, nCtrl - 2)
        }
        if s.firms[i].auditTimer > 0 { m += cfg.auditMarginBp }
        if s.firms[i].eventModTimer > 0 { m += s.firms[i].eventMod }
        s.firms[i].margin = clamp(m, cfg.marginMinBp, cfg.marginMaxBp)
    }
    return s
}

/// Spec 6.3. Returns the new state and the raw (pre-pull) shares. Needs a positive total weight.
public func updateShares(_ state: GameState) -> (GameState, [Int]) {
    var s = state
    let cfg = s.cfg
    var w: [Int] = []
    var total = 0
    for f in s.firms {
        let boost = f.boostTimer > 0 ? f.boost : 0
        let wi = f.share * stanceWeight(f.stance, cfg) * (10000 + boost)
        w.append(wi)
        total += wi
    }
    precondition(total != 0, "updateShares: total weight is zero")
    var raw: [Int] = []
    for wi in w { raw.append(tdiv(wi * 10000, total)) }
    var nxt: [Int] = []
    var sum = 0
    for (i, r) in raw.enumerated() {
        let n = r + tdiv((cfg.baseShare[i] - r) * cfg.lambdaBp, 10000)
        nxt.append(n)
        sum += n
    }
    let residual = 10000 - sum
    var best = 0
    var i = 1
    while i < nxt.count {
        if nxt[i] > nxt[best] { best = i }  // strict: ties keep the lowest index
        i += 1
    }
    nxt[best] += residual
    for k in 0..<s.firms.count { s.firms[k].share = nxt[k] }
    return (s, raw)
}

/// Spec 6.10 step 5.4 using firm.margin and the new shares. Sets piPrev := pi afterwards.
public func valuations(_ state: GameState) -> GameState {
    var s = state
    let cfg = s.cfg
    for i in 0..<s.firms.count {
        var f = s.firms[i]
        f.rev = bp(s.rT, f.share)
        f.pi = bp(f.rev, f.margin)
        f.piBar = tdiv(cfg.smoothNewBp * f.pi + cfg.smoothPrevBp * f.piPrev, 10000)
        f.v = max(cfg.valueFloor, cfg.valueMult * f.piBar)
        f.vc = max(0, cfg.valueMult * f.piBar)
        f.fund = cfg.valueMult * bp(f.rev, cfg.baseMargin[i])
        s.firms[i] = f
    }
    for i in 0..<s.firms.count { s.firms[i].piPrev = s.firms[i].pi }
    return s
}

/// Spec 6.4: controlled seats/3 of Pi (signed); minority 25% payout, /3.
public func cashflow(_ state: GameState) -> GameState {
    var s = state
    let cfg = s.cfg
    for f in s.firms {
        if f.seats >= 2 {
            s.cash += tdiv(f.pi * f.seats, 3)
        } else if f.seats == 1 {
            s.cash += tdiv(bp(max(f.pi, 0), cfg.minorityPayoutBp), 3)
        }
    }
    return s
}

public func interest(_ state: GameState) -> GameState {
    var s = state
    let rate = s.heat >= s.cfg.seatHotHeat ? s.cfg.interestHotBp : s.cfg.interestBp
    s.cash -= bp(s.debt, rate)
    return s
}

/// Office order; pay only if held, toggled on and affordable. Skipped otherwise (no debt).
public func payRetainers(_ state: GameState) -> GameState {
    var s = state
    for i in 0..<s.offices.count {
        s.offices[i].paid = 0
        if s.offices[i].held != 0 && s.offices[i].retainerOn != 0 && s.cash >= s.cfg.retainer[i] {
            s.cash -= s.cfg.retainer[i]
            s.offices[i].paid = 1
        }
    }
    return s
}

public func collateral(_ state: GameState) -> Int {
    var t = 0
    for f in state.firms { t += tdiv(f.vc * f.seats, 3) }
    return t
}

/// 50% of collateral; honours the quarter-scoped ltvBp override (A13).
public func dMax(_ state: GameState) -> Int {
    let ltv = state.ltvBp > 0 ? state.ltvBp : state.cfg.ltvBp
    return bp(collateral(state), ltv)
}

private func pickSale(_ state: GameState) -> Int {
    var minority: [Int] = []
    var major: [Int] = []
    for (i, f) in state.firms.enumerated() {
        if f.seats == 1 { minority.append(i) } else if f.seats >= 2 { major.append(i) }
    }
    let pool = minority.isEmpty ? major : minority
    var best = pool[0]
    for i in pool.dropFirst() where state.firms[i].v < state.firms[best].v {  // strict: lowest index wins ties
        best = i
    }
    return best
}

/// Spec 6.6 exactly. Returns (state, events, iterations); iterations = sweeps + sales (A4).
/// Traps if the iteration bound (25) is exceeded, like the reference assert.
public func marginCallLoop(_ state: GameState) -> (GameState, [SettleEvent], Int) {
    var s = state
    let cfg = s.cfg
    var events: [SettleEvent] = []
    var iters = 0
    while true {
        if s.debt <= dMax(s) && s.cash >= 0 { break }
        if s.debt > 0 && s.cash > 0 {
            let pay = min(s.cash, s.debt)
            s.cash -= pay
            s.debt -= pay
            iters += 1
            events.append(.marginCallSweep(pay))
            continue
        }
        var totalSeats = 0
        for f in s.firms { totalSeats += f.seats }
        if totalSeats == 0 {
            if s.cash >= 0 && s.debt == 0 { break }
            s.bankrupt = 1
            events.append(.bankruptcy)
            break
        }
        let i = pickSale(s)
        let seatNo = s.firms[i].seats
        let proceeds = bp(tdiv(s.firms[i].v, 3), cfg.forcedSaleBp)
        s.cash += proceeds
        s.firms[i].seats -= 1
        iters += 1
        events.append(.marginCallSold(firm: i, seatNo: seatNo, proceeds: proceeds))
    }
    precondition(iters <= maxLoopIterations, "margin loop exceeded bound")
    return (s, events, iters)
}

/// Spec 6.10 step 5 in order. No Heat/DOJ, actions or events.
public func settle(_ state: GameState) -> (GameState, [SettleEvent]) {
    var s = state
    s.rT = bp(s.rT, 10000 + s.growthBp)  // 5.1
    s = modifiers(s)                      // 5.2
    s = updateShares(s).0                 // 5.3
    s = valuations(s)                     // 5.4
    s = cashflow(s)                       // 5.5
    s = interest(s)                       // 5.6
    s = payRetainers(s)                   // 5.7
    var events: [SettleEvent] = [.sharesUpdated(s.firms.map { $0.share })]
    let (s2, ev, _) = marginCallLoop(s)   // 5.8
    s = s2
    events.append(contentsOf: ev)
    var ctrl = 0
    for f in s.firms where controlled(f) { ctrl += f.share }
    s.sCtrlLast = ctrl                    // after the margin loop (6.7)
    return (s, events)
}
