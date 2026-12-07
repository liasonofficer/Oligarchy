// Event card, Finance and Actions menus (play.py `event_entries`, `finance_entries`, `actions_entries`).
// Every row carries its availability straight from the engine's `LegalActions`; greyed rows carry reason text.
import Foundation
import MVEEngine

public enum AmountVerb: String, Equatable, Sendable { case borrow, repay, lobby }

public struct AmountSpec: Equatable, Sendable {
    public let verb: AmountVerb
    /// nil when no amount is currently allowed.
    public let range: ClosedRange<Int>?
    public var rangeText: String {
        guard let r = range else { return "none" }
        return "\(Fmt.money(r.lowerBound)) to \(Fmt.money(r.upperBound))"
    }
}

public struct MenuRow: Equatable, Sendable, Identifiable {
    public let id: String
    public let title: String
    /// The concrete action to perform. nil for rows that need an amount or a target first.
    public let action: Action?
    public let amount: AmountSpec?
    /// Audit targets (children) for the Regulator row.
    public let targets: [MenuRow]
    public let isAvailable: Bool
    public let reason: RejectReason?
    /// Plain words for a greyed row; nil when available.
    public let reasonText: String?
    public var isGreyed: Bool { !isAvailable }

    init(id: String, title: String, action: Action?, amount: AmountSpec? = nil, targets: [MenuRow] = [],
         availability: Availability, why: String? = nil) {
        self.id = id
        self.title = title
        self.action = action
        self.amount = amount
        self.targets = targets
        switch availability {
        case .available:
            isAvailable = true; reason = nil; reasonText = nil
        case .unavailable(let r):
            isAvailable = false; reason = r
            reasonText = why ?? ReasonText.text(r)
        }
    }
}

public struct MenuSection: Equatable, Sendable, Identifiable {
    public var id: String { title }
    public let title: String
    public let rows: [MenuRow]
}

// MARK: Event card

public struct EventOptionModel: Equatable, Sendable, Identifiable {
    public var id: String { choice }
    public let choice: String
    public let title: String               // "Option A: cash -$2.00M; Antitrust Risk +5"
    public let effects: [String]           // plain-words effect lines (empty: "no direct effect")
    public let costText: String?           // "costs $2.00M and 5 Influence" for a priced option
    public let action: Action
    public let isAvailable: Bool
    public let reason: RejectReason?
    public let reasonText: String?
}

public struct EventCardModel: Equatable, Sendable {
    public let card: Int
    public let name: String
    public let title: String               // "Event card: Credit Crunch"
    public let options: [EventOptionModel]

    public init?(_ legal: LegalActions) {
        guard let m = legal.event else { return nil }
        card = m.card
        name = m.name
        title = "Event card: \(m.name)"
        var out: [EventOptionModel] = m.options.map { EventCardModel.option($0, card: m.card) }
        if out.count == 1, out[0].choice == "A" {      // card without a choice: show B greyed, as play.py does
            out.append(EventOptionModel(
                choice: "B", title: "Option B", effects: [], costText: nil, action: .chooseEvent("B"),
                isAvailable: false, reason: .choiceNotOffered, reasonText: "this card has no choice"))
        }
        options = out
    }

    static func effects(_ d: OptionDelta) -> [String] {
        var out: [String] = []
        if d.cash != 0 { out.append("cash \(Fmt.signedMoney(d.cash))") }
        if d.influence != 0 { out.append("Influence \(Fmt.signedInt(d.influence))") }
        if d.heat != 0 { out.append("Antitrust Risk \(Fmt.signedInt(d.heat))") }
        if d.loyaltyTotal != 0 { out.append("office loyalty \(Fmt.signedInt(d.loyaltyTotal)) in total") }
        if let g = d.growthBp { out.append("market growth this quarter \(Fmt.pct(g))") }
        if let l = d.ltvBp { out.append("borrowing limit LTV \(Fmt.pct(l)) this quarter") }
        for m in d.firmMods {
            if m.boostTimer > 0 && m.boost != 0 {
                out.append("\(Fmt.firmName(m.firm)) share weight \(Fmt.pct(m.boost)) for \(m.boostTimer)q")
            }
            if m.eventModTimer > 0 && m.eventMod != 0 {
                out.append("\(Fmt.firmName(m.firm)) margin \(Fmt.pct(m.eventMod)) for \(m.eventModTimer)q")
            }
        }
        return out
    }

    static func option(_ o: EventOptionInfo, card: Int) -> EventOptionModel {
        let eff = o.delta.map(effects) ?? []
        var cost: String?
        if o.cashCost > 0 || o.influenceCost > 0 {
            var parts: [String] = []
            if o.cashCost > 0 { parts.append(Fmt.money(o.cashCost)) }
            if o.influenceCost > 0 { parts.append("\(o.influenceCost) Influence") }
            cost = "costs " + parts.joined(separator: " and ")
        }
        switch o.availability {
        case .available:
            return EventOptionModel(
                choice: o.choice,
                title: "Option \(o.choice): " + (eff.isEmpty ? "no direct effect" : eff.joined(separator: "; ")),
                effects: eff, costText: cost, action: .chooseEvent(o.choice), isAvailable: true, reason: nil,
                reasonText: nil)
        case .unavailable(let r):
            let why = r == .choiceNotOffered ? "you cannot afford its cost" : ReasonText.text(r)
            return EventOptionModel(
                choice: o.choice, title: "Option \(o.choice)", effects: [], costText: cost,
                action: .chooseEvent(o.choice), isAvailable: false, reason: r, reasonText: why)
        }
    }
}

// MARK: Finance

public struct FinanceMenuModel: Equatable, Sendable {
    public let actionsLeft: Int
    public let header: String
    public let sections: [MenuSection]
    public var rows: [MenuRow] { sections.flatMap(\.rows) }

    public init?(_ legal: LegalActions, state s: GameState) {
        guard let m = legal.finance else { return nil }
        actionsLeft = m.actionsLeft
        header = "Finance actions left this quarter: \(m.actionsLeft)"
        var credit: [MenuRow] = []
        let room = m.borrow.range?.upperBound ?? 0
        credit.append(MenuRow(
            id: "borrow", title: "Borrow (credit room \(Fmt.money(room)))", action: nil,
            amount: AmountSpec(verb: .borrow, range: m.borrow.range), availability: m.borrow.availability))
        let repayMax = m.repay.range?.upperBound ?? 0
        credit.append(MenuRow(
            id: "repay", title: "Repay debt (up to \(Fmt.money(repayMax)))", action: nil,
            amount: AmountSpec(verb: .repay, range: m.repay.range), availability: m.repay.availability))
        var stance: [MenuRow] = []
        for (i, f) in s.firms.enumerated() {
            let name = Fmt.firmName(i)
            if f.seats >= 2 {
                for opt in m.stances where opt.firm == i && !opt.isCurrent {
                    stance.append(MenuRow(
                        id: "stance-\(i)-\(opt.stance)", title: "Set \(name) stance to \(Names.stance(opt.stance))",
                        action: .setStance(firm: i, stance: opt.stance), availability: opt.availability))
                }
            } else if let opt = m.stances.first(where: { $0.firm == i && $0.stance == 1 }) {
                stance.append(MenuRow(
                    id: "stance-\(i)", title: "Set \(name) stance", action: .setStance(firm: i, stance: 1),
                    availability: opt.availability))
            }
        }
        let retainers = m.retainers.map { r in
            MenuRow(
                id: "retainer-\(r.office)",
                title: "Retainer \(r.isOn ? "OFF" : "ON") for \(Names.office(r.office)) (costs "
                    + "\(Fmt.money(r.costPerQuarter))/q while held)",
                action: .setRetainer(office: r.office, on: !r.isOn), availability: r.availability)
        }
        let end = MenuRow(id: "endFinance", title: "End finance phase (go to actions)", action: .endFinance,
                          availability: m.endFinance)
        sections = [MenuSection(title: "Credit", rows: credit), MenuSection(title: "Stances", rows: stance),
                    MenuSection(title: "Retainers", rows: retainers), MenuSection(title: "Done", rows: [end])]
    }
}

// MARK: Actions

public struct ActionsMenuModel: Equatable, Sendable {
    public let ap: Int
    public let header: String
    public let sections: [MenuSection]
    public var rows: [MenuRow] { sections.flatMap(\.rows) }

    public init?(_ legal: LegalActions, state s: GameState) {
        guard let m = legal.actions else { return nil }
        let cfg = s.cfg
        ap = m.ap
        header = "Action points \(m.ap)/\(cfg.apPerQuarter)"
        let lobby = MenuRow(
            id: "lobby",
            title: "Lobby for Influence (min \(Fmt.money(cfg.lobbyMin)); e.g. \(Fmt.money(2000)) -> "
                + "+\(lobbyDI(2000, s.heat, cfg)), \(Fmt.money(5000)) -> +\(lobbyDI(5000, s.heat, cfg)))",
            action: nil, amount: AmountSpec(verb: .lobby, range: m.lobby.range), availability: m.lobby.availability)
        let seats = m.seats.map { o -> MenuRow in
            let name = Fmt.firmName(o.firm)
            guard let no = o.seatNo, let price = o.price else {
                return MenuRow(id: "seat-\(o.firm)", title: "All 3 seats of \(name) held",
                               action: .buySeat(firm: o.firm), availability: o.availability)
            }
            var extra = ""
            if o.influenceCost > 0 { extra += " + \(o.influenceCost) Influence" }
            if let h = o.controlHeat { extra += ", gains control, Antitrust Risk +\(h)" }
            return MenuRow(id: "seat-\(o.firm)", title: "Buy seat \(no) of \(name) for \(Fmt.money(price))\(extra)",
                           action: .buySeat(firm: o.firm), availability: o.availability)
        }
        let captures = m.captures.map {
            MenuRow(id: "capture-\($0.office)", title: "Capture \(Names.office($0.office)) (\($0.influenceCost) Influence)",
                    action: .captureOffice($0.office), availability: $0.availability)
        }
        let reinforce = m.reinforce.map {
            MenuRow(id: "reinforce-\($0.office)",
                    title: "Reinforce \(Names.office($0.office)) (\(Fmt.money($0.cost)), +\(cfg.reinforceGain) loyalty)",
                    action: .reinforce($0.office), availability: $0.availability)
        }
        let targets = m.auditTargets.map {
            MenuRow(id: "audit-\($0.firm)", title: "Audit \(Fmt.firmName($0.firm))",
                    action: .usePower(office: officeRegulator, target: $0.firm), availability: $0.availability)
        }
        let audit = MenuRow(
            id: "audit",
            title: "Regulator: audit a rival firm (Antitrust Risk +\(cfg.auditHeat), its margin \(Fmt.pct(cfg.auditMarginBp)) "
                + "for \(cfg.auditTimer)q)",
            action: nil, targets: targets, availability: m.audit.availability)
        let qa = quashAmount(s.quashUses + 1, cfg)
        let quash = MenuRow(
            id: "quash",
            title: "Attorney General: quash probe (\(Fmt.money(cfg.quashCost)), Antitrust Risk -\(qa.map(String.init) ?? "none left"))",
            action: .usePower(office: officeAttorneyGeneral, target: nil), availability: m.quash.availability)
        let subsidy = MenuRow(
            id: "subsidy",
            title: "Senate Chair: emergency subsidy (+\(Fmt.money(cfg.subsidyCash)) cash, Antitrust Risk +\(cfg.subsidyHeat))",
            action: .usePower(office: officeSenate, target: nil), availability: m.subsidy.availability)
        var prior = 0
        for k in s.prLog where k >= s.q - 4 && k < s.q { prior += 1 }
        let pr = MenuRow(
            id: "prSpin", title: "PR spin (\(Fmt.money(cfg.prCost)), Antitrust Risk -\(prAmount(prior, cfg)))",
            action: .prSpin, availability: m.prSpin.availability)
        let adv = MenuRow(id: "advance", title: "END THE QUARTER: advance to settlement", action: .advance,
                          availability: m.advance)
        sections = [
            MenuSection(title: "Influence", rows: [lobby]),
            MenuSection(title: "Seats", rows: seats),
            MenuSection(title: "Offices", rows: captures + reinforce),
            MenuSection(title: "Powers", rows: [audit, quash, subsidy]),
            MenuSection(title: "Antitrust Risk", rows: [pr]),
            MenuSection(title: "Done", rows: [adv]),
        ]
    }
}
