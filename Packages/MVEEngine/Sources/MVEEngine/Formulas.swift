// Pure rule formulas (spec v2 sections 6.4-6.8; mirrors tools/mve_ref/formulas.py). Integers only.
// Every product is formed in full before a single tdiv/bp truncation (SD5).

/// Monopoly Heat excess: max(0, tdiv((sCtrl - floor) * slope, 10000)). sCtrl in bp.
public func monopolyExcess(_ sCtrl: Int, _ cfg: Config = .default) -> Int {
    max(0, tdiv((sCtrl - cfg.monopolyFloorBp) * cfg.monopolySlope, 10000))
}

/// Lobby Influence gained for spending x cash: isqrtFloor(tdiv(coef * xe, 10000)).
/// When heat >= seatHotHeat the spend is first scaled by lobbyHotNum/lobbyHotDen. x must be >= 0.
public func lobbyDI(_ x: Int, _ heat: Int, _ cfg: Config = .default) -> Int {
    let xe = heat >= cfg.seatHotHeat ? tdiv(x * cfg.lobbyHotNum, cfg.lobbyHotDen) : x
    return isqrtFloor(tdiv(cfg.lobbyCoef * xe, 10000))
}

/// DOJ draw probability in bp, capped at 10000. ag shifts the start by agShift.
public func dojP(_ heat: Int, _ ag: Bool, _ cfg: Config = .default) -> Int {
    let a = ag ? cfg.agShift : 0
    return min(10000, cfg.dojSlopeBp * max(0, heat - cfg.dojStart - a))
}

/// Board-seat price from price basis pb. seatNo must be 1...3 (the Python reference raises ValueError).
public func seatPrice(_ pb: Int, _ seatNo: Int, _ heat: Int, _ audited: Bool, _ cfg: Config = .default) -> Int {
    precondition(seatNo >= 1 && seatNo <= 3, "seatNo must be 1..3")
    let third = tdiv(pb, 3)
    let price: Int
    if seatNo == 1 {
        price = bp(third, cfg.seat1MultBp)
    } else if seatNo == 2 {
        price = bp(third, heat >= cfg.seatHotHeat ? cfg.seat2MultHotBp : cfg.seat2MultBp)
    } else {
        price = bp(third, cfg.seat3MultBp)
    }
    return audited ? bp(price, cfg.auditedPriceBp) : price
}

/// Funding value: valueMult * bp(rev, mbase).
public func fund(_ rev: Int, _ mbase: Int, _ cfg: Config = .default) -> Int {
    cfg.valueMult * bp(rev, mbase)
}

/// PR spin Heat reduction after u prior uses: max(prFloor, prBase - prStep * u).
public func prAmount(_ u: Int, _ cfg: Config = .default) -> Int {
    max(cfg.prFloor, cfg.prBase - cfg.prStep * u)
}

/// Quash Heat reduction for the 1-based k-th use; nil once the run cap is exhausted (or k < 1).
public func quashAmount(_ k: Int, _ cfg: Config = .default) -> Int? {
    if k < 1 || k > cfg.quashHeat.count { return nil }
    return cfg.quashHeat[k - 1]
}
