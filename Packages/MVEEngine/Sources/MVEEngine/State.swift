// Game state (spec v2 sections 4, 6.1, 6.2). Mirrors tools/mve_ref/state.py. Integers only;
// firms, offices, deck and logs are arrays iterated by index.

public let stanceStandard = 0
public let stancePredatory = 1
public let stanceGouge = 2
public let nFirms = 4
public let nOffices = 3  // 0 Regulator, 1 Attorney General, 2 Senate Chair

public enum Phase: String, Sendable, Equatable {
    case event, finance, actions, aiRivals, settlement, heatDoj, runOver
}

public struct Firm: Sendable, Equatable {
    public var share = 0
    public var seats = 0
    public var stance = stanceStandard
    public var margin = 0
    public var rev = 0
    public var pi = 0
    public var piPrev = 0
    public var piBar = 0
    public var v = 0
    public var vc = 0
    public var fund = 0
    public var auditTimer = 0
    public var defenseTimer = 0
    public var divestLock = 0
    public var everDivested = 0
    public var boost = 0
    public var boostTimer = 0
    public var eventMod = 0
    public var eventModTimer = 0
    public init() {}
}

public struct Office: Sendable, Equatable {
    public var held = 0
    public var loyalty = 0
    public var retainerOn = 0
    public var paid = 0
    public var tenure = 0
    public var cooldown = 0
    public var uses = 0
    public var usedThisQ = 0
    public init() {}
}

public struct GameState: Sendable, Equatable {
    public var seed: UInt64 = 0
    public var rngState: UInt64 = 0
    public var deck: [Int] = []
    public var deckPos = 0
    public var phase: Phase = .event
    public var q = 0
    public var ap = 2
    public var financeActions = 0
    public var rT = 0
    public var growthBp = 0
    public var growthTimer = 0
    public var cash = 0
    public var debt = 0
    public var influence = 0
    public var heat = 0
    public var ltvBp = 0
    public var ltvTimer = 0
    public var sCtrlLast = 0
    public var bankrupt = 0
    public var firms: [Firm] = []
    public var offices: [Office] = []
    public var quashUses = 0
    public var subsidyUses = 0
    public var prLog: [Int] = []
    public var eventLog: [Int] = []
    public var indicted = 0
    public var score = 0
    public var dojRolls = 0
    public var cfg = Config.default
    public init() {}
}

/// Spec 6.1/6.2 start state. A2: always shuffle (11 draws), then overwrite if a deck is injected.
public func newGame(seed: UInt64, config cfg: Config = .default, deck: [Int]? = nil) -> GameState {
    var rng = SplitMix64(state: seed)
    var shuffled = shuffle12(&rng)
    if let d = deck {
        precondition(d.count == 12)
        shuffled = d
    }
    var firms: [Firm] = []
    var i = 0
    while i < nFirms {
        var f = Firm()
        let rev = bp(cfg.r0, cfg.baseShare[i])
        let pi = bp(rev, cfg.baseMargin[i])
        f.share = cfg.baseShare[i]
        f.seats = i == 0 ? 2 : 0
        f.margin = cfg.baseMargin[i]
        f.rev = rev
        f.pi = pi
        f.piPrev = pi
        f.piBar = pi  // PiPrev = Pi_0, so the 60/40 blend returns Pi_0 exactly
        f.v = max(cfg.valueFloor, cfg.valueMult * pi)
        f.vc = max(0, cfg.valueMult * pi)
        f.fund = cfg.valueMult * bp(rev, cfg.baseMargin[i])
        firms.append(f)
        i += 1
    }
    var s = GameState()
    s.seed = seed
    s.rngState = rng.state
    s.deck = shuffled
    s.deckPos = 0
    s.phase = .event
    s.q = 0
    s.ap = cfg.apPerQuarter
    s.rT = cfg.r0
    s.growthBp = cfg.growthBp
    s.cash = cfg.cash0
    s.debt = cfg.debt0
    s.influence = cfg.influence0
    s.heat = cfg.heat0
    s.sCtrlLast = cfg.baseShare[0]
    s.firms = firms
    s.offices = Array(repeating: Office(), count: nOffices)
    s.cfg = cfg
    return s
}
