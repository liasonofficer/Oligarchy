import PlutocracyCore
import SwiftUI

enum RunDisplayMode: String, CaseIterable, Identifiable {
    case office = "Office"
    case plainList = "Plain list"
    var id: String { rawValue }
}

/// Top-bar mode switcher shared between `RunScaffold` and `OfficeRunView`.
struct OfficeModeToggle: View {
    @Binding var mode: RunDisplayMode

    var body: some View {
        HStack(spacing: 0) {
            modeToggleButton("Office", selected: mode == .office, id: "office.mode.office") {
                mode = .office
            }
            modeToggleButton("Plain list", selected: mode == .plainList, id: "office.mode.plainList") {
                mode = .plainList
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
}

private enum OfficeRunSheet: String, Identifiable {
    case bank
    case computer
    case folders
    case phone
    case newspaper
    case calendar

    var id: String { rawValue }
}

/// Office-first main screen during an active run: shows the live pixel-art corporate office
/// with live whiteboard numbers, object-triggered real game actions, a Bank button for borrowing/repaying,
/// direct phase-advance dock controls, and a toggleable Plain list fallback (automatic at AX5).
struct OfficeRunView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let controller: GameController
    @Binding var displayMode: RunDisplayMode
    @Binding var showDashboard: Bool

    @State private var selectedObject: OfficeObject?
    @State private var focusRequestID = 0
    @State private var resetPanRequestID = 0
    @State private var activeSheet: OfficeRunSheet?

    private var effectiveMode: RunDisplayMode {
        dynamicTypeSize.isAccessibilitySize ? .plainList : displayMode
    }

    private var dashboard: DashboardModel? {
        controller.snapshot.map(DashboardModel.init)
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

    private var endFinanceRow: MenuRow? {
        financeModel?.rows.first { $0.id == "endFinance" }
    }

    private var advanceRow: MenuRow? {
        actionsModel?.rows.first { $0.id == "advance" }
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
        if case .quarterSummary = controller.screen { return .calendar }
        if let key = dashboard?.phaseKey {
            return OfficeObject.highlighted(for: key)
        }
        return .whiteboard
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
        .onAppear(perform: syncSummarySheet)
        .onChange(of: activeSheet) { _, newValue in
            if newValue == nil {
                selectedObject = nil
                resetPanRequestID += 1
            }
        }
        .onChange(of: showDashboard) { _, isShowing in
            if !isShowing {
                selectedObject = nil
                resetPanRequestID += 1
            }
        }
        .onChange(of: phaseKey) { _, _ in
            selectedObject = nil
            if effectiveMode == .office, case .quarterSummary = controller.screen {
                activeSheet = .calendar
            } else {
                activeSheet = nil
                resetPanRequestID += 1
            }
        }
    }

    private func syncSummarySheet() {
        if effectiveMode == .office, case .quarterSummary = controller.screen {
            activeSheet = .calendar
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

                    runDock(stackedButtons: dynamicTypeSize >= .xxLarge)
                        .padding(.horizontal, Theme.Spacing.l)
                        .padding(.vertical, dynamicTypeSize >= .xxLarge ? Theme.Spacing.m : Theme.Spacing.ml)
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
            resetPanRequestID: resetPanRequestID,
            showHints: true,
            interactive: true,
            hideHotspotsFromAccessibility: false,
            dashboard: dashboard
        ) { obj in
            handleObjectTap(obj)
        }
    }

    private func runDock(stackedButtons: Bool) -> some View {
        VStack(alignment: .leading, spacing: dynamicTypeSize >= .xxLarge ? Theme.Spacing.m : Theme.Spacing.ml) {
            phaseHeaderView
                .frame(maxWidth: .infinity, alignment: .leading)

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
            if let m = financeModel {
                Text(m.header)
                    .font(Theme.Typography.headlineSerif)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("finance.header")
            }
        case .actions:
            if let m = actionsModel {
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
            return "Tap Bank to borrow or repay, Computer for stances, Phone for retainers."
        case .actions:
            return "Tap Folders for board seats, Phone for offices and lobbying."
        case .quarterSummary:
            return "Review quarter settlement results on the Wall calendar to advance."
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
            if let row = endFinanceRow {
                directPhaseActionButton(title: "End Finance", systemImage: "calendar", row: row)
            }
        case .actions:
            if let row = advanceRow {
                directPhaseActionButton(title: "Settle Quarter", systemImage: "calendar", row: row)
            }
        default:
            EmptyView()
        }
    }

    private func directPhaseActionButton(title: String, systemImage: String, row: MenuRow) -> some View {
        Button {
            if let action = row.action {
                controller.perform(action)
            }
        } label: {
            VStack(alignment: .center, spacing: Theme.Spacing.xs) {
                HStack(spacing: Theme.Spacing.xs) {
                    Image(systemName: systemImage)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(row.isGreyed ? Theme.Palette.overlaySubtext : Theme.Palette.overlayBrass)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(Theme.Typography.headlineSerif)
                        .foregroundStyle(row.isGreyed ? Theme.Palette.overlaySubtext : Theme.Palette.overlayText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85) // visual
                }
                if row.isGreyed, let why = row.reasonText {
                    Text(why)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.overlaySubtext)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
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
        .disabled(row.isGreyed)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(row.isGreyed ? "\(row.title). Unavailable: \(row.reasonText ?? "")" : row.title)
        .accessibilityIdentifier("row.\(row.id)")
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

    // MARK: Plain list fallback view (always active at AX5 or when toggled)

    @ViewBuilder
    private var plainListBody: some View {
        Group {
            switch controller.screen {
            case .event:
                if let m = controller.legal.flatMap(EventCardModel.init) {
                    EventView(controller: controller, model: m)
                }
            case .finance:
                if let m = financeModel {
                    FinanceView(controller: controller, model: m)
                }
            case .actions:
                if let m = actionsModel {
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
                sections: finance.sections.filter { $0.title == "Credit" },
                emptyMessage: "No credit actions are available right now."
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
                sections: finance.sections.filter { $0.title == "Stances" },
                emptyMessage: "No firm stance actions are available right now."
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
                sections: actions.sections.filter { $0.title == "Seats" },
                emptyMessage: "No board seat actions are available right now."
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
                sections: finance.sections.filter { $0.title == "Retainers" },
                emptyMessage: "No political retainers are available right now."
            )
        } else if let actions = actionsModel {
            menuSectionsList(
                header: actions.header,
                sections: actions.sections.filter {
                    ["Influence", "Offices", "Powers", "Antitrust Risk"].contains($0.title)
                },
                emptyMessage: "No political or lobbying actions are available right now."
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
            calendarPhaseList(
                header: finance.header,
                dash: dashboard,
                doneRow: finance.rows.first { $0.id == "endFinance" }
            )
        } else if let actions = actionsModel {
            calendarPhaseList(
                header: actions.header,
                dash: dashboard,
                doneRow: actions.rows.first { $0.id == "advance" }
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

    private func calendarPhaseList(header: String, dash: DashboardModel?, doneRow: MenuRow?) -> some View {
        List {
            if let dash {
                Section("Quarter progress") {
                    Text("Quarter \(dash.quarter) of \(dash.quarters) • \(dash.phase)")
                        .font(Theme.Typography.headlineSerif)
                    Text(header)
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.textSecondary)
                }
            }
            if let row = doneRow {
                Section("Done") {
                    Button { tap(row) } label: {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(row.title).multilineTextAlignment(.leading)
                            if let why = row.reasonText {
                                Text(why)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(Theme.Palette.textSecondary)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .disabled(row.isGreyed)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(row.isGreyed ? "\(row.title). Unavailable: \(row.reasonText ?? "")" : row.title)
                    .accessibilityIdentifier("calendar.\(row.id)")
                }
            }
        }
    }

    private func menuSectionsList(header: String, sections: [MenuSection], emptyMessage: String) -> some View {
        let nonEmpty = sections.filter { !$0.rows.isEmpty }
        return List {
            Section {
                Text(header).font(Theme.Typography.headline)
            }
            if nonEmpty.isEmpty {
                Section {
                    Text(emptyMessage)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                ForEach(nonEmpty) { sec in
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
    }

    private func tap(_ row: MenuRow) {
        if let action = row.action {
            controller.perform(action)
        } else if row.amount != nil {
            amountRow = row
        }
    }
}
