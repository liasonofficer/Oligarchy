import PlutocracyCore
import SwiftUI

private enum DashboardDisplayMode: String, CaseIterable, Identifiable {
    case office = "Office"
    case plainList = "Plain list"
    var id: String { rawValue }
}

private enum DashboardAnchor: Hashable {
    case quarter
    case balanceSheet
    case risk
    case activeEffects
    case firms
    case offices
}

struct DashboardView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    let model: DashboardModel

    @State private var displayMode: DashboardDisplayMode = .office
    @State private var selectedObject: OfficeObject?
    @State private var focusRequestID = 0
    @State private var showStancesSheet = false

    private var effectiveMode: DashboardDisplayMode {
        dynamicTypeSize.isAccessibilitySize ? .plainList : displayMode
    }

    /// Highlights the most relevant object for the current phase.
    private var phaseObject: OfficeObject {
        switch model.phase {
        case "Event": return .newspaper
        case "Finance": return .computer
        case "Actions": return .folders
        default: return .calendar
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if !dynamicTypeSize.isAccessibilitySize {
                        Picker("View mode", selection: $displayMode) {
                            ForEach(DashboardDisplayMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if effectiveMode == .office {
                        officeDioramaCard { obj in
                            handleSelection(obj, proxy: proxy)
                        }
                    }

                    quarterHeaderCard
                        .id(DashboardAnchor.quarter)

                    positionSection
                        .id(DashboardAnchor.balanceSheet)

                    riskSection
                        .id(DashboardAnchor.risk)

                    activeEffectsSection
                        .id(DashboardAnchor.activeEffects)

                    firmsSection
                        .id(DashboardAnchor.firms)

                    officesSection
                        .id(DashboardAnchor.offices)
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.Palette.background.ignoresSafeArea())
            .sheet(isPresented: $showStancesSheet) {
                FirmStancesSheet(firms: model.firms)
            }
        }
    }

    // MARK: Interactive isometric office + object bar

    private func officeDioramaCard(onSelect: @escaping (OfficeObject) -> Void) -> some View {
        let dioramaHeight = verticalSizeClass == .compact
            ? Theme.Metrics.dioramaDashboardLandscape
            : Theme.Metrics.dioramaDashboardPortrait

        return VStack(spacing: 0) {
            OfficeDioramaView(
                selected: selectedObject,
                highlighted: phaseObject,
                focusObject: selectedObject,
                focusRequestID: focusRequestID,
                showHints: false,
                interactive: true,
                panMode: .horizontalScroll,
                hideHotspotsFromAccessibility: true,
                dashboard: model,
                onSelect: onSelect
            )
            .frame(height: dioramaHeight)

            Rectangle()
                .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                .frame(height: Theme.Stroke.hairline)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Theme.Spacing.m) {
                    ForEach(OfficeObject.allCases) { obj in
                        let isSelected = selectedObject == obj
                        Button {
                            onSelect(obj)
                        } label: {
                            HStack(spacing: Theme.Spacing.xs) {
                                Image(systemName: obj.systemImage)
                                    .font(Theme.Typography.caption)
                                    .foregroundStyle(isSelected ? Theme.Palette.accentForeground : Theme.Palette.brass)
                                    .accessibilityHidden(true)
                                Text(obj.title)
                                    .font(Theme.Typography.badge)
                                    .foregroundStyle(isSelected ? Theme.Palette.accentForeground : Theme.Palette.textPrimary)
                            }
                            .padding(.horizontal, Theme.Spacing.ml)
                            .padding(.vertical, Theme.Spacing.m)
                            .background(
                                isSelected ? Theme.Palette.accent : Theme.Palette.surfaceElevated,
                                in: RoundedRectangle(cornerRadius: Theme.Radius.small)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.small)
                                    .stroke(
                                        isSelected ? Theme.Palette.brass : Theme.Palette.border,
                                        lineWidth: Theme.Stroke.hairline
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(obj.title). \(obj.subtitle)")
                    }
                }
                .padding(.horizontal, Theme.Spacing.ml)
                .padding(.vertical, Theme.Spacing.m)
            }
            .background(Theme.Palette.surface)
        }
        .ledgerCard()
    }

    private func handleSelection(_ obj: OfficeObject, proxy: ScrollViewProxy) {
        selectedObject = obj
        focusRequestID += 1
        switch obj {
        case .whiteboard:
            withAnimation { proxy.scrollTo(DashboardAnchor.balanceSheet, anchor: .top) }
        case .computer:
            showStancesSheet = true
        case .folders:
            withAnimation { proxy.scrollTo(DashboardAnchor.firms, anchor: .top) }
        case .phone:
            withAnimation { proxy.scrollTo(DashboardAnchor.offices, anchor: .top) }
        case .newspaper:
            withAnimation { proxy.scrollTo(DashboardAnchor.activeEffects, anchor: .top) }
        case .calendar:
            withAnimation { proxy.scrollTo(DashboardAnchor.quarter, anchor: .top) }
        }
    }

    // MARK: Quarter header

    private var quarterHeaderCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            AdaptiveStack {
                Text("Quarter \(model.quarter) of \(model.quarters)")
                    .font(Theme.Typography.title)
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Theme.Spacing.m)
                Text(model.phase)
                    .font(Theme.Typography.badge)
                    .foregroundStyle(Theme.Palette.accent)
                    .padding(.horizontal, Theme.Spacing.m)
                    .padding(.vertical, Theme.Spacing.s)
                    .background(
                        Theme.Palette.accent.opacity(Theme.Opacity.badgeFill),
                        in: RoundedRectangle(cornerRadius: Theme.Radius.small)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.small)
                            .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
                    )
            }
            Text(model.apLine)
                .font(Theme.Typography.caption)
                .foregroundStyle(Theme.Palette.textSecondary)
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Spacing.l)
        .ledgerCard()
    }

    // MARK: Balance sheet

    private var positionSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            sectionHeading("Balance sheet")

            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Net worth")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Text(model.scoreText)
                        .font(Theme.Typography.numberHero)
                        .foregroundStyle(model.score < 0 ? Theme.Palette.negative : Theme.Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Spacing.l)
                .background(Theme.Palette.surfaceElevated)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(model.labels.score)
                .accessibilityIdentifier("dash.net.worth")

                ledgerDivider

                row("Cash", model.cashText, label: model.labels.cash,
                    valueColor: model.cash < 0 ? Theme.Palette.negative : Theme.Palette.positive)
                ledgerDivider
                row("Debt", model.debtText, label: model.labels.debt,
                    valueColor: model.debt > 0 ? Theme.Palette.negative : Theme.Palette.textSecondary)
                ledgerDivider
                row("Credit limit", model.dMaxText, label: model.labels.dMax,
                    valueColor: Theme.Palette.textSecondary)
                ledgerDivider
                row("Influence", "\(model.influence)", label: model.labels.influence,
                    valueColor: Theme.Palette.brass)
            }
            .ledgerCard()
        }
    }

    private func row(_ title: String, _ value: String, label: String, valueColor: Color) -> some View {
        KeyValueRow(
            title: title,
            value: value,
            label: label,
            id: "dash." + title.lowercased().replacingOccurrences(of: " ", with: "."),
            valueColor: valueColor
        )
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.ml)
    }

    // MARK: Antitrust Risk

    private var riskAccent: Color {
        guard model.indictHeat > 0 else { return Theme.Palette.heatLow }
        if model.heat * 4 >= model.indictHeat * 3 { return Theme.Palette.heatHigh }
        if model.heat * 2 >= model.indictHeat { return Theme.Palette.heatMid }
        return Theme.Palette.heatLow
    }

    private var riskSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            sectionHeading("Antitrust Risk")

            HStack(alignment: .top, spacing: Theme.Spacing.ml) {
                Rectangle()
                    .fill(riskAccent)
                    .frame(width: Theme.Stroke.accentBar)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    HeatGauge(heat: model.heat, limit: model.indictHeat)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(model.labels.heat)

                    Text(model.indictLine)
                        .font(Theme.Typography.headlineSerif)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)

                    Text(model.dojLine)
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(model.dojBp > 0 ? Theme.Palette.negative : Theme.Palette.textSecondary)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(model.labels.doj)

                    if let note = model.agShiftNote {
                        Text(note)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Palette.brass)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Theme.Spacing.l)
            .ledgerCard()
        }
    }

    // MARK: Active effects

    private var activeEffectsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            sectionHeading("Active effects")

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                if model.activeEffects.isEmpty {
                    Text("No active macro or regulatory effects this quarter.")
                        .font(Theme.Typography.subheadline)
                        .foregroundStyle(Theme.Palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(model.activeEffects, id: \.self) { effect in
                        HStack(alignment: .top, spacing: Theme.Spacing.m) {
                            Rectangle()
                                .fill(Theme.Palette.warning)
                                .frame(width: Theme.Stroke.accentBar)
                                .accessibilityHidden(true)
                            Text(effect)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .ledgerCard()
        }
    }

    // MARK: Firms

    private var firmsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            sectionHeading("Firms")

            VStack(spacing: 0) {
                ForEach(Array(model.firms.enumerated()), id: \.element.id) { idx, f in
                    if idx > 0 { ledgerDivider }
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        AdaptiveStack {
                            HStack(spacing: Theme.Spacing.m) {
                                Text(f.name)
                                    .font(Theme.Typography.headlineSerif)
                                    .foregroundStyle(Theme.Palette.textPrimary)
                                SeatPips(seats: f.seats)
                                    .accessibilityHidden(true)
                            }
                            Spacer(minLength: Theme.Spacing.m)
                            Text(f.status)
                                .font(Theme.Typography.badge)
                                .foregroundStyle(f.seats >= 2 ? Theme.Palette.accent : Theme.Palette.textSecondary)
                                .padding(.horizontal, Theme.Spacing.m)
                                .padding(.vertical, Theme.Spacing.xs)
                                .background(
                                    (f.seats >= 2 ? Theme.Palette.accent : Theme.Palette.textSecondary)
                                        .opacity(Theme.Opacity.badgeFill),
                                    in: RoundedRectangle(cornerRadius: Theme.Radius.small)
                                )
                        }
                        Text("Share \(f.share), seats \(f.seatsText), value \(f.valueText), \(f.stance)")
                            .font(Theme.Typography.numberSmall)
                            .foregroundStyle(Theme.Palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if !f.timers.isEmpty {
                            Text(f.timersText)
                                .font(Theme.Typography.badge)
                                .foregroundStyle(Theme.Palette.warning)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, Theme.Spacing.ml)
                    .accessibilityElement(children: .combine)
                }
            }
            .ledgerCard()
        }
    }

    // MARK: Offices

    private var officesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            sectionHeading("Offices")

            VStack(spacing: 0) {
                ForEach(Array(model.offices.enumerated()), id: \.element.id) { idx, o in
                    if idx > 0 { ledgerDivider }
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        HStack(spacing: Theme.Spacing.m) {
                            Image(systemName: o.held ? "checkmark.seal.fill" : "seal")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(o.held ? Theme.Palette.brass : Theme.Palette.textSecondary)
                                .accessibilityHidden(true)
                            Text(o.name)
                                .font(Theme.Typography.headlineSerif)
                                .foregroundStyle(Theme.Palette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(o.detail)
                            .font(Theme.Typography.caption)
                            .foregroundStyle(o.held ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                            .monospacedDigit()
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, Theme.Spacing.ml)
                    .accessibilityElement(children: .combine)
                }
            }
            .ledgerCard()
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(Theme.Typography.sectionHeading)
            .foregroundStyle(Theme.Palette.textSecondary)
    }

    private var ledgerDivider: some View {
        Divider()
            .overlay(Theme.Palette.border)
    }
}

private extension View {
    func ledgerCard() -> some View {
        self
            .background(Theme.Palette.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
            )
    }
}

/// Three boardroom seat pips showing how many of a firm's 3 seats the player holds.
private struct SeatPips: View {
    let seats: Int

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<3, id: \.self) { index in
                Rectangle()
                    .fill(index < seats ? (seats >= 2 ? Theme.Palette.accent : Theme.Palette.brass) : Theme.Palette.surfaceElevated)
                    .overlay(
                        Rectangle()
                            .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
                    )
                    .frame(width: Theme.Metrics.seatPip, height: Theme.Metrics.seatPip)
            }
        }
    }
}

/// Quick live firm-stance view opened when tapping the Computer on the office desk.
private struct FirmStancesSheet: View {
    @Environment(\.dismiss) private var dismiss
    let firms: [FirmRowModel]

    var body: some View {
        NavigationStack {
            List(firms) { firm in
                HStack {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(firm.name)
                            .font(Theme.Typography.headlineSerif)
                        Text("\(firm.status) • seats \(firm.seatsText)")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Palette.textSecondary)
                    }
                    Spacer()
                    Text(firm.stance)
                        .font(Theme.Typography.badge)
                        .foregroundStyle(Theme.Palette.accent)
                        .padding(.horizontal, Theme.Spacing.m)
                        .padding(.vertical, Theme.Spacing.xs)
                        .background(
                            Theme.Palette.accent.opacity(Theme.Opacity.badgeFill),
                            in: RoundedRectangle(cornerRadius: Theme.Radius.small)
                        )
                }
                .accessibilityElement(children: .combine)
            }
            .navigationTitle("Firm stances")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Integer-only gauge: 20 segments, filled = heat * 20 / limit (rounded up while heat > 0), coloured by band.
struct HeatGauge: View {
    let heat: Int
    let limit: Int
    private let segments = 20

    private var filled: Int {
        guard limit > 0, heat > 0 else { return 0 }
        return min(segments, max(1, (heat * segments + limit - 1) / limit))
    }

    private var tint: Color {
        guard limit > 0 else { return Theme.Palette.heatLow }
        if heat * 4 >= limit * 3 { return Theme.Palette.heatHigh }
        if heat * 2 >= limit { return Theme.Palette.heatMid }
        return Theme.Palette.heatLow
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            ForEach(0..<segments, id: \.self) { i in
                if i == segments / 2 {
                    Rectangle()
                        .fill(Theme.Palette.borderBrass)
                        .frame(width: Theme.Stroke.hairline, height: Theme.Metrics.gaugeHeight)
                        .padding(.horizontal, Theme.Spacing.xs)
                }
                RoundedRectangle(cornerRadius: Theme.Radius.xs)
                    .fill(i < filled ? tint : Theme.Palette.surfaceElevated)
                    .frame(height: Theme.Metrics.gaugeHeight)
            }
        }
    }
}
