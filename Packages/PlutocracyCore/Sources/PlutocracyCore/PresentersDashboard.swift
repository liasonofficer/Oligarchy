// DashboardModel: the always-visible state panel (play.py `screen_lines`). Built from a read-only GameState.
import Foundation
import MVEEngine

public struct FirmRowModel: Equatable, Sendable, Identifiable {
    public var id: Int { index }
    public let index: Int
    public let name: String            // "C1"
    public let shareBp: Int
    public let share: String           // "23.93%"
    public let seats: Int
    public let seatsText: String       // "2/3"
    public let value: Int              // V in $1k
    public let valueText: String
    public let stance: String
    public let status: String          // "CONTROLLED" / "independent" / "minority"
    public let timers: [String]        // empty when none
    public let timersText: String      // play.py form, "-" when none
}

public struct OfficeRowModel: Equatable, Sendable, Identifiable {
    public var id: Int { index }
    public let index: Int
    public let name: String
    public let held: Bool
    public let loyalty: Int
    public let retainerOn: Bool
    public let retainerCost: Int
    public let retainerText: String    // "ON ($2.31M/q)" / "off ($2.31M/q)"
    public let usesText: String        // "1/3", "0/unlimited"; "" when not held
    public let usedThisQuarter: Bool
    public let tenure: Int
    public let cooldown: Int
    public let captureCost: Int
    public let detail: String          // one plain line for the row
}

public struct VoiceOverLabels: Equatable, Sendable {
    public let cash: String
    public let debt: String
    public let dMax: String
    public let influence: String
    public let heat: String
    public let doj: String
    public let score: String
}

/// Which step of the quarter the run is in. Views switch on this, never on the display wording in `phase`.
public enum PhaseKey: Equatable, Sendable, CaseIterable {
    case event, finance, actions, rivals, settlement, riskAndDoj, runOver

    init(_ p: Phase) {
        switch p {
        case .event: self = .event
        case .finance: self = .finance
        case .actions: self = .actions
        case .aiRivals: self = .rivals
        case .settlement: self = .settlement
        case .heatDoj: self = .riskAndDoj
        case .runOver: self = .runOver
        }
    }
}

/// How serious the current Antitrust Risk is, taken from the rules (spec v2 section 6.8).
public enum RiskLevel: Equatable, Sendable, CaseIterable {
    case calm            // no effects
    case watched         // seats and interest are dearer
    case investigation   // a DOJ probe can happen
    case indicted        // at the indictment limit

    static func of(heat: Int, agHeld: Bool, cfg: Config) -> RiskLevel {
        if heat >= cfg.indictHeat { return .indicted }
        if dojP(heat, agHeld, cfg) > 0 { return .investigation }
        return heat >= cfg.seatHotHeat ? .watched : .calm
    }
}

public struct DashboardModel: Equatable, Sendable {
    public let quarter: Int
    public let quarters: Int
    public let phase: String
    public let phaseKey: PhaseKey
    public let score: Int              // S, position score so far
    public let cash: Int
    public let debt: Int
    public let dMax: Int
    public let influence: Int
    public let heat: Int
    public let indictHeat: Int
    public let riskLevel: RiskLevel
    public let indictLine: String      // "Antitrust Risk 5 (indicted at 100)"
    public let dojBp: Int              // chance at the CURRENT Antitrust Risk
    public let dojLine: String         // "DOJ probe chance at this Antitrust Risk: 23.93%"
    public let dojNote: String         // current Antitrust Risk vs post-settlement Antitrust Risk
    public let agShiftNote: String?    // only while the Attorney General is held
    public let ap: Int
    public let apMax: Int
    public let financeActions: Int
    public let financeCap: Int
    public let activeEffects: [String]
    public let firms: [FirmRowModel]
    public let offices: [OfficeRowModel]
    public let labels: VoiceOverLabels

    public var cashText: String { Fmt.money(cash) }
    public var debtText: String { Fmt.money(debt) }
    public var dMaxText: String { Fmt.money(dMax) }
    public var scoreText: String { Fmt.money(score) }
    public var apLine: String { "Action points \(ap)/\(apMax)   finance actions \(financeActions)/\(financeCap)" }

    public init(_ s: GameState) {
        let cfg = s.cfg
        let q = max(s.q, 1)
        let held = s.offices.count > 1 && s.offices[1].held != 0
        let p = dojP(s.heat, held, cfg)
        let S = positionScore(s)
        let dm = MVEEngine.dMax(s)
        quarter = q
        quarters = cfg.quarters
        phase = Names.phase(s.phase)
        phaseKey = PhaseKey(s.phase)
        score = S
        cash = s.cash
        debt = s.debt
        dMax = dm
        influence = s.influence
        heat = s.heat
        indictHeat = cfg.indictHeat
        riskLevel = RiskLevel.of(heat: s.heat, agHeld: held, cfg: cfg)
        indictLine = "Antitrust Risk \(s.heat) (indicted at \(cfg.indictHeat))"
        dojBp = p
        dojLine = "DOJ probe chance at this Antitrust Risk: \(Fmt.pct(p))"
        dojNote = "This is the chance at your current Antitrust Risk. It is updated at settlement before the DOJ roll, "
            + "so the roll uses the post-settlement risk. Antitrust Risk \(cfg.seatHotHeat) or more makes seats and interest dearer."
        agShiftNote = held ? "Attorney General in office: -\(cfg.agShift) Antitrust Risk shift" : nil
        ap = s.ap
        apMax = cfg.apPerQuarter
        financeActions = s.financeActions
        financeCap = cfg.financeActionCap
        var live: [String] = []
        if s.growthTimer > 0 { live.append("market growth \(Fmt.pct(s.growthBp)) this quarter") }
        if s.ltvTimer > 0 && s.ltvBp != 0 { live.append("borrowing limit LTV \(Fmt.pct(s.ltvBp)) this quarter") }
        if s.prLog.contains(s.q) { live.append("PR spin used this quarter") }
        activeEffects = live
        firms = s.firms.enumerated().map { DashboardModel.firmRow($0.offset, $0.element) }
        offices = s.offices.enumerated().map { DashboardModel.officeRow($0.offset, $0.element, cfg) }
        labels = VoiceOverLabels(
            cash: VoiceOver.cash(s.cash), debt: VoiceOver.debt(s.debt), dMax: VoiceOver.dMax(dm),
            influence: VoiceOver.influence(s.influence), heat: VoiceOver.heat(s.heat, indictAt: cfg.indictHeat),
            doj: VoiceOver.doj(p), score: VoiceOver.score(S))
    }

    static func timers(_ f: Firm) -> [String] {
        var t: [String] = []
        if f.auditTimer > 0 { t.append("audit \(f.auditTimer)q") }
        if f.defenseTimer > 0 { t.append("defense \(f.defenseTimer)q") }
        if f.divestLock > 0 { t.append("divest lock \(f.divestLock)q") }
        if f.boostTimer > 0 && f.boost != 0 { t.append("share boost \(Fmt.pct(f.boost)) \(f.boostTimer)q") }
        if f.eventModTimer > 0 && f.eventMod != 0 { t.append("margin event \(Fmt.pct(f.eventMod)) \(f.eventModTimer)q") }
        return t
    }

    static func firmRow(_ i: Int, _ f: Firm) -> FirmRowModel {
        let t = timers(f)
        return FirmRowModel(
            index: i, name: Fmt.firmName(i), shareBp: f.share, share: Fmt.pct(f.share), seats: f.seats,
            seatsText: "\(f.seats)/3", value: f.v, valueText: Fmt.money(f.v), stance: Names.stance(f.stance),
            status: f.seats >= 2 ? "CONTROLLED" : f.seats == 0 ? "independent" : "minority",
            timers: t, timersText: t.isEmpty ? "-" : t.joined(separator: ", "))
    }

    static func officeRow(_ o: Int, _ off: Office, _ cfg: Config) -> OfficeRowModel {
        let cost = cfg.retainer.indices.contains(o) ? cfg.retainer[o] : 0
        let cap = cfg.powerCap.indices.contains(o) ? cfg.powerCap[o] : 0
        let capture = cfg.captureCost.indices.contains(o) ? cfg.captureCost[o] : 0
        let held = off.held != 0
        let on = off.retainerOn != 0
        let retainer = "\(on ? "ON" : "off") (\(Fmt.money(cost))/q)"
        let uses = held ? (cap != 0 ? "\(off.uses)/\(cap)" : "\(off.uses)/unlimited") : ""
        let detail: String
        if held {
            detail = "HELD  loyalty \(off.loyalty)  retainer \(retainer)  power uses \(uses)"
                + (off.usedThisQ != 0 ? " (used this quarter)" : "") + "  tenure \(off.tenure)q"
        } else {
            detail = "not held  capture cost \(capture) Influence  retainer pre-armed \(on ? "ON" : "off")"
                + (off.cooldown > 0 ? "  recapture cooldown \(off.cooldown)q" : "")
        }
        return OfficeRowModel(
            index: o, name: Names.office(o), held: held, loyalty: off.loyalty, retainerOn: on, retainerCost: cost,
            retainerText: retainer, usesText: uses, usedThisQuarter: off.usedThisQ != 0, tenure: off.tenure,
            cooldown: off.cooldown, captureCost: capture, detail: detail)
    }
}
