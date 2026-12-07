import PlutocracyCore
import SwiftUI

private enum RunDisplayMode: String, CaseIterable, Identifiable {
    case office = "Office"
    case plainList = "Plain list"
    var id: String { rawValue }
}

private enum OfficeRunSheet: String, Identifiable {
    case bank
    case computer
    case folders
    case phone
    case newspaper
    case calendar

    var id: String { rawValue }

    var officeObject: OfficeObject? {
        switch self {
        case .bank: return nil
        case .computer: return .computer
        case .folders: return .folders
        case .phone: return .phone
        case .newspaper: return .newspaper
        case .calendar: return .calendar
        }
    }
}

/// Office-first main screen during an active run: shows the live pixel-art corporate office
/// with live whiteboard numbers, object-triggered real game actions, a Bank button for borrowing/repaying,
/// and a toggleable Plain list fallback (automatic at AX5).
struct OfficeRunView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let controller: GameController
    @Binding var showDashboard: Bool

    @State private var displayMode: RunDisplayMode = .office
    @State private var selectedObject: OfficeObject?
    @State private var focusRequestID = 0
    @State private var activeSheet: OfficeRunSheet?

    private var effectiveMode: RunDisplayMode {
        dynamicTypeSize.isAccessibilitySize ? .plainList : displayMode
    }

    private var dashboard: DashboardModel? {
        controller.snapshot.map(DashboardModel.init)
    }

    private var phaseKey: String {
        let q = dashboard?.quarter ?? 0
        switch controller.screen {
        case .event: return "event-\(q)"
        case .finance: return "finance-\(q)"
        case .actions: return "actions-\(q)"
        case .quarterSummary: return "summary-\(q)"
        default: return "other-\(q)"
        }
    }

    private var phaseHighlight: OfficeObject {
        switch controller.screen {
        case .event: return .newspaper
        case .finance: return .computer
        case .actions: return .folders
        case .quarterSummary: return .calendar
        default: return .whiteboard
        }
    }

    var body: some View {
        Group {
            if effectiveMode == .plainList {
                plainListBody
            } else {
                officeBody
            }
        }
        .sheet(item: $activeSheet) { sheet in
            OfficeActionSheet(controller: controller, sheet: sheet)
                .presentationBackground(Theme.Palette.background)
                .tint(Theme.Palette.accent)
        }
        .onChange(of: activeSheet) { _, newValue in
            if newValue == nil {
                selectedObject = nil
            }
        }
        .onChange(of: phaseKey) { _, _ in
            activeSheet = nil
            selectedObject = nil
        }
    }

    // MARK: Office-first layout

    private var officeBody: some View {
        GeometryReader { geo in
            if geo.size.width > geo.size.height {
                HStack(spacing: 0) {
                    dioramaStage
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .overlay(alignment: .trailing) {
                            Rectangle()
                                .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                                .frame(width: Theme.Stroke.hairline)
                        }

                    ScrollView {
                        runDock(stackedButtons: true)
                            .padding(Theme.Spacing.l)
                    }
                    .frame(width: 290) // layout
                    .background(Theme.Palette.dioramaCanvas)
                }
                .background(Theme.Palette.dioramaCanvas)
            } else {
                VStack(spacing: 0) {
                    dioramaStage
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    runDock(stackedButtons: false)
                        .padding(.horizontal, Theme.Spacing.l)
                        .padding(.vertical, Theme.Spacing.ml)
                        .background(Theme.Palette.dioramaCanvas)
                        .overlay(alignment: .top) {
                            Rectangle()
                                .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                                .frame(height: Theme.Stroke.hairline)
                        }
                }
                .background(Theme.Palette.dioramaCanvas)
            }
        }
    }

    private var dioramaStage: some View {
        OfficeDioramaView(
            selected: selectedObject,
            highlighted: phaseHighlight,
            focusObject: selectedObject,
            focusRequestID: focusRequestID,
            showHints: true,
            interactive: true,
            panMode: .free2D,
            hideHotspotsFromAccessibility: false,
            dashboard: dashboard
        ) { obj in
            handleObjectTap(obj)
        }
    }

    private func runDock(stackedButtons: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.ml) {
            HStack(alignment: .center, spacing: Theme.Spacing.m) {
                phaseHeaderView
                    .frame(maxWidth: .infinity, alignment: .leading)
                modeToggle
            }

            Text(phaseGuidance)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.overlaySubtext)
                .fixedSize(horizontal: false, vertical: true)

            if stackedButtons {
                VStack(spacing: Theme.Spacing.s) {
                    bankButton(fullWidth: true)
                    quickPhaseCTA
                }
            } else {
                HStack(spacing: Theme.Spacing.m) {
                    bankButton(fullWidth: false)
                    quickPhaseCTA
                }
            }
        }
    }

    private func bankButton(fullWidth: Bool) -> some View {
        Button {
            selectedObject = nil
            activeSheet = .bank
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: "building.columns.fill")
                    .font(Theme.Typography.caption)
                    .accessibilityHidden(true)
                Text("Bank")
                    .font(Theme.Typography.headlineSerif)
            }
            .foregroundStyle(Theme.Palette.dioramaCanvas)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: Theme.Metrics.minTouchHeight)
            .background(Theme.Palette.overlayBrass, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .stroke(Theme.Palette.borderBrass, lineWidth: Theme.Stroke.hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("office.bank")
        .accessibilityHint("Opens Bank credit lines to borrow or repay debt")
    }

    @ViewBuilder
    private var phaseHeaderView: some View {
        switch controller.screen {
        case .event:
            if let m = controller.legal.flatMap(EventCardModel.init) {
                Text(m.title)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("event.title")
            }
        case .finance:
            if let l = controller.legal, let s = controller.snapshot, let m = FinanceMenuModel(l, state: s) {
                Text(m.header)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("finance.header")
            }
        case .actions:
            if let l = controller.legal, let s = controller.snapshot, let m = ActionsMenuModel(l, state: s) {
                Text(m.header)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("actions.header")
            }
        case .quarterSummary:
            if let r = controller.summary {
                let m = QuarterSummaryModel(r)
                Text(m.title)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        default:
            EmptyView()
        }
    }

    private var phaseGuidance: String {
        switch controller.screen {
        case .event:
            return "Tap the Newspaper on the desk to read the briefing and choose your response."
        case .finance:
            return "Tap Bank to borrow or repay, Computer for stances, Phone for retainers, Calendar to end finance."
        case .actions:
            return "Tap Folders for board seats, Phone for offices and lobbying, Calendar to settle the quarter."
        case .quarterSummary:
            return "Tap the Wall calendar to review quarter settlement results and advance."
        default:
            return "Tap any object in the office to act."
        }
    }

    @ViewBuilder
    private var quickPhaseCTA: some View {
        switch controller.screen {
        case .event:
            dockSecondaryButton("Read Newspaper", systemImage: "newspaper.fill") {
                handleObjectTap(.newspaper)
            }
        case .quarterSummary:
            dockSecondaryButton("Quarter Summary", systemImage: "calendar") {
                handleObjectTap(.calendar)
            }
        case .finance:
            dockSecondaryButton("End Finance", systemImage: "calendar") {
                handleObjectTap(.calendar)
            }
        case .actions:
            dockSecondaryButton("Settle Quarter", systemImage: "calendar") {
                handleObjectTap(.calendar)
            }
        default:
            EmptyView()
        }
    }

    private func dockSecondaryButton(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.xs) {
                Image(systemName: systemImage)
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.overlayBrass)
                    .accessibilityHidden(true)
                Text(title)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85) // visual
            }
            .frame(maxWidth: .infinity, minHeight: Theme.Metrics.minTouchHeight)
            .padding(.horizontal, Theme.Spacing.ml)
            .padding(.vertical, Theme.Spacing.m)
            .background(Theme.Palette.overlaySurface, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
            )
        }
        .buttonStyle(.plain)
    }

    private var modeToggle: some View {
        HStack(spacing: 0) {
            modeToggleButton("Office", selected: displayMode == .office, id: "office.mode.office") {
                displayMode = .office
            }
            modeToggleButton("Plain list", selected: displayMode == .plainList, id: "office.mode.plainList") {
                displayMode = .plainList
            }
        }
        .background(Theme.Palette.overlaySurface, in: RoundedRectangle(cornerRadius: Theme.Radius.small))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.small)
                .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
        )
    }

    private func modeToggleButton(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.Typography.badge)
                .foregroundStyle(selected ? Theme.Palette.dioramaCanvas : Theme.Palette.overlayText)
                .padding(.horizontal, Theme.Spacing.m)
                .padding(.vertical, Theme.Spacing.s)
                .background(
                    selected ? Theme.Palette.overlayBrass : Color.clear,
                    in: RoundedRectangle(cornerRadius: Theme.Radius.small)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    // MARK: Plain list fallback view (always active at AX5 or when toggled)

    private var plainListBody: some View {
        VStack(spacing: 0) {
            if !dynamicTypeSize.isAccessibilitySize {
                HStack {
                    Text("Plain list mode")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Spacer()
                    Button("Back to Office") {
                        displayMode = .office
                    }
                    .font(Theme.Typography.badge)
                    .foregroundStyle(Theme.Palette.brass)
                    .accessibilityIdentifier("office.mode.office")
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.s)
                .background(Theme.Palette.surfaceElevated)
                Divider()
                    .overlay(Theme.Palette.border)
            }

            switch controller.screen {
            case .event:
                if let m = controller.legal.flatMap(EventCardModel.init) {
                    EventView(controller: controller, model: m)
                }
            case .finance:
                if let l = controller.legal, let s = controller.snapshot, let m = FinanceMenuModel(l, state: s) {
                    FinanceView(controller: controller, model: m)
                }
            case .actions:
                if let l = controller.legal, let s = controller.snapshot, let m = ActionsMenuModel(l, state: s) {
                    ActionsView(controller: controller, model: m)
                }
            case .quarterSummary:
                if let r = controller.summary {
                    SummaryView(controller: controller, model: QuarterSummaryModel(r))
                }
            default:
                EmptyView()
            }
        }
        .background(Theme.Palette.background)
    }

    // MARK: Object routing

    private func handleObjectTap(_ obj: OfficeObject) {
        selectedObject = obj
        focusRequestID += 1
        switch obj {
        case .whiteboard:
            showDashboard = true
        case .computer:
            activeSheet = .computer
        case .folders:
            activeSheet = .folders
        case .phone:
            activeSheet = .phone
        case .newspaper:
            activeSheet = .newspaper
        case .calendar:
            activeSheet = .calendar
        }
    }
}

// MARK: Real action sheets opened by Bank and Office objects

private struct OfficeActionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let controller: GameController
    let sheet: OfficeRunSheet
    @State private var amountRow: MenuRow?

    private var title: String {
        switch sheet {
        case .bank: return "Bank"
        case .computer: return "Computer • Stances"
        case .folders: return "Folders • Firms & Seats"
        case .phone: return "Phone • Politics"
        case .newspaper: return "Newspaper • Briefing"
        case .calendar: return "Wall calendar • Quarter"
        }
    }

    private var financeModel: FinanceMenuModel? {
        guard case .finance = controller.screen,
              let legal = controller.legal,
              let state = controller.snapshot
        else { return nil }
        return FinanceMenuModel(legal, state: state)
    }

    private var actionsModel: ActionsMenuModel? {
        guard case .actions = controller.screen,
              let legal = controller.legal,
              let state = controller.snapshot
        else { return nil }
        return ActionsMenuModel(legal, state: state)
    }

    private var dashboard: DashboardModel? {
        controller.snapshot.map(DashboardModel.init)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch sheet {
                case .bank:
                    bankBody
                case .computer:
                    computerBody
                case .folders:
                    foldersBody
                case .phone:
                    phoneBody
                case .newspaper:
                    newspaperBody
                case .calendar:
                    calendarBody
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background.ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(item: $amountRow) { row in
                AmountSheet(controller: controller, row: row)
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private var bankBody: some View {
        if let finance = financeModel {
            menuSectionsList(
                header: finance.header,
                sections: finance.sections.filter { $0.title == "Credit" }
            )
        } else if let dash = dashboard {
            List {
                Section("Liquidity") {
                    KeyValueRow(title: "Cash", value: dash.cashText, label: dash.labels.cash, id: "bank.cash", valueColor: Theme.Palette.positive)
                    KeyValueRow(title: "Debt", value: dash.debtText, label: dash.labels.debt, id: "bank.debt", valueColor: dash.debt > 0 ? Theme.Palette.negative : Theme.Palette.textSecondary)
                    KeyValueRow(title: "Credit limit", value: dash.dMaxText, label: dash.labels.dMax, id: "bank.dmax")
                }
                Section {
                    Text("Borrowing and repaying debt are available during Finance.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var computerBody: some View {
        if let finance = financeModel {
            menuSectionsList(
                header: finance.header,
                sections: finance.sections.filter { $0.title == "Stances" }
            )
        } else if let dash = dashboard {
            List {
                Section("Current firm stances") {
                    ForEach(dash.firms) { firm in
                        HStack {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                Text(firm.name).font(Theme.Typography.headlineSerif)
                                Text("\(firm.status) • seats \(firm.seatsText)")
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Palette.textSecondary)
                            }
                            Spacer()
                            Text(firm.stance)
                                .font(Theme.Typography.badge)
                                .foregroundStyle(Theme.Palette.accent)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section {
                    Text("Firm stances can be changed during Finance.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var foldersBody: some View {
        if let actions = actionsModel {
            menuSectionsList(
                header: actions.header,
                sections: actions.sections.filter { $0.title == "Seats" }
            )
        } else if let dash = dashboard {
            List {
                Section("Firms & board seats") {
                    ForEach(dash.firms) { firm in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            HStack {
                                Text(firm.name).font(Theme.Typography.headlineSerif)
                                Spacer()
                                Text(firm.status)
                                    .font(Theme.Typography.badge)
                                    .foregroundStyle(Theme.Palette.accent)
                            }
                            Text("Share \(firm.share) • seats \(firm.seatsText) • value \(firm.valueText)")
                                .font(Theme.Typography.numberSmall)
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section {
                    Text("Buying board seats opens during Actions.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var phoneBody: some View {
        if let finance = financeModel {
            menuSectionsList(
                header: finance.header,
                sections: finance.sections.filter { $0.title == "Retainers" }
            )
        } else if let actions = actionsModel {
            menuSectionsList(
                header: actions.header,
                sections: actions.sections.filter {
                    ["Influence", "Offices", "Powers", "Antitrust Risk"].contains($0.title)
                }
            )
        } else if let dash = dashboard {
            List {
                Section("Political offices") {
                    ForEach(dash.offices) { office in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(office.name).font(Theme.Typography.headlineSerif)
                            Text(office.detail)
                                .font(Theme.Typography.caption)
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Section {
                    Text("Retainers are set during Finance; lobbying, office capture, and powers open during Actions.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var newspaperBody: some View {
        if case .event = controller.screen, let m = controller.legal.flatMap(EventCardModel.init) {
            List {
                Section("Breaking Headline") {
                    Text(m.title)
                        .font(Theme.Typography.headlineSerif)
                }
                Section("Choose an option") {
                    ForEach(m.options) { o in
                        Button { controller.perform(o.action) } label: {
                            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                Text(o.title).multilineTextAlignment(.leading)
                                if let c = o.costText {
                                    Text(c).font(Theme.Typography.caption).foregroundStyle(Theme.Palette.textSecondary)
                                }
                                if let why = o.reasonText {
                                    Text(why)
                                        .font(Theme.Typography.caption)
                                        .foregroundStyle(Theme.Palette.textSecondary)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(!o.isAvailable)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(o.isAvailable ? o.title : "\(o.title). Unavailable: \(o.reasonText ?? "")")
                        .accessibilityIdentifier("event.option.\(o.choice)")
                    }
                }
            }
        } else if let dash = dashboard {
            List {
                Section("Active effects") {
                    if dash.activeEffects.isEmpty {
                        Text("No active macro or regulatory effects this quarter.")
                            .font(Theme.Typography.subheadline)
                            .foregroundStyle(Theme.Palette.textSecondary)
                    } else {
                        ForEach(dash.activeEffects, id: \.self) { effect in
                            Text(effect).font(Theme.Typography.subheadline)
                        }
                    }
                }
                Section("Antitrust & DOJ") {
                    Text(dash.indictLine).font(Theme.Typography.subheadline)
                    Text(dash.dojLine).font(Theme.Typography.caption).foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var calendarBody: some View {
        if case .quarterSummary = controller.screen, let summary = controller.summary {
            SummaryView(controller: controller, model: QuarterSummaryModel(summary))
        } else if let finance = financeModel {
            menuSectionsList(
                header: finance.header,
                sections: finance.sections.filter { $0.title == "Done" }
            )
        } else if let actions = actionsModel {
            menuSectionsList(
                header: actions.header,
                sections: actions.sections.filter { $0.title == "Done" }
            )
        } else if let dash = dashboard {
            List {
                Section("Quarter progress") {
                    Text("Quarter \(dash.quarter) of \(dash.quarters) • \(dash.phase)")
                        .font(Theme.Typography.headlineSerif)
                    Text(dash.apLine)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
        }
    }

    private func menuSectionsList(header: String, sections: [MenuSection]) -> some View {
        List {
            Section {
                Text(header).font(Theme.Typography.headline)
            }
            ForEach(sections) { sec in
                Section(sec.title) {
                    ForEach(sec.rows) { row in
                        MenuRowView(row: row) { tap(row) }
                        if row.isAvailable {
                            ForEach(row.targets) { target in
                                MenuRowView(row: target, indent: true) { tap(target) }
                            }
                        }
                    }
                }
            }
        }
    }

    private func tap(_ row: MenuRow) {
        if let action = row.action {
            controller.perform(action)
        } else if row.amount != nil {
            amountRow = row
        }
    }
}
