import PlutocracyCore
import SwiftUI

/// One tappable menu row. A greyed row is disabled and shows its reason text under the title.
struct MenuRowView: View {
    let row: MenuRow
    var indent = false
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row.title).multilineTextAlignment(.leading)
                if let why = row.reasonText {
                    Text(why).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, indent ? 16 : 0)
        }
        .disabled(row.isGreyed)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(row.isGreyed ? "\(row.title). Unavailable: \(row.reasonText ?? "")" : row.title)
        .accessibilityIdentifier("row.\(row.id)")
    }
}

/// Four numbers in a row, or a 2x2 grid at accessibility sizes (capped there so the strip leaves room for the screen).
struct StripGrid<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder var content: () -> Content

    var body: some View {
        if size.isAccessibilitySize {
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                      alignment: .leading, spacing: 4, content: content)
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        } else {
            HStack(content: content)
        }
    }
}

/// Compact numbers strip with a button for the full dashboard (a sheet), so the phase view gets the screen.
struct StatusStrip: View {
    let model: DashboardModel
    @Binding var showDashboard: Bool

    private var riskColor: Color {
        guard model.indictHeat > 0 else { return Theme.Palette.overlayText }
        if model.heat * 4 >= model.indictHeat * 3 { return Theme.Palette.heatHigh }
        if model.heat * 2 >= model.indictHeat { return Theme.Palette.heatMid }
        return Theme.Palette.overlayText
    }

    var body: some View {
        Button { showDashboard = true } label: {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                HStack(spacing: Theme.Spacing.m) {
                    Text("Q\(model.quarter)/\(model.quarters) \(model.phase)")
                        .font(Theme.Typography.badge)
                        .foregroundStyle(Theme.Palette.brass)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(Theme.Typography.caption)
                        .foregroundStyle(Theme.Palette.brass)
                        .accessibilityHidden(true)
                }
                StripGrid {
                    Text("Cash \(model.cashText)")
                        .foregroundStyle(Theme.Palette.overlayText)
                        .accessibilityLabel(model.labels.cash)
                    Text("Debt \(model.debtText)")
                        .foregroundStyle(model.debt > 0 ? Theme.Palette.heatMid : Theme.Palette.overlaySubtext)
                        .accessibilityLabel(model.labels.debt)
                    Text("Risk \(model.heat)")
                        .foregroundStyle(riskColor)
                        .accessibilityLabel(model.labels.heat)
                    Text("Inf \(model.influence)")
                        .foregroundStyle(Theme.Palette.brass)
                        .accessibilityLabel(model.labels.influence)
                }
                .font(Theme.Typography.numberSmall)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.Palette.dioramaCanvas)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                    .frame(height: Theme.Stroke.hairline)
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("status.strip")
        .accessibilityHint("Opens the full dashboard")
    }
}

// MARK: Event

struct EventView: View {
    let controller: GameController
    let model: EventCardModel

    var body: some View {
        List {
            Section {
                Text(model.title).font(.headline).accessibilityIdentifier("event.title")
            }
            Section("Choose an option") {
                ForEach(model.options) { o in
                    Button { controller.perform(o.action) } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.title).multilineTextAlignment(.leading)
                            if let c = o.costText { Text(c).font(.footnote).foregroundStyle(.secondary) }
                            if let why = o.reasonText {
                                Text(why).font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.leading)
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
    }
}

// MARK: Finance and Actions

struct FinanceView: View {
    let controller: GameController
    let model: FinanceMenuModel
    @State private var amountRow: MenuRow?

    var body: some View {
        List {
            Section { Text(model.header).font(.headline).accessibilityIdentifier("finance.header") }
            ForEach(model.sections) { sec in
                Section(sec.title) {
                    ForEach(sec.rows) { r in
                        MenuRowView(row: r) { tap(r) }
                    }
                }
            }
        }
        .sheet(item: $amountRow) { r in AmountSheet(controller: controller, row: r) }
    }

    private func tap(_ r: MenuRow) {
        if let a = r.action { controller.perform(a) } else if r.amount != nil { amountRow = r }
    }
}

struct ActionsView: View {
    let controller: GameController
    let model: ActionsMenuModel
    @State private var amountRow: MenuRow?

    var body: some View {
        List {
            Section { Text(model.header).font(.headline).accessibilityIdentifier("actions.header") }
            ForEach(model.sections) { sec in
                Section(sec.title) {
                    ForEach(sec.rows) { r in
                        MenuRowView(row: r) { tap(r) }
                        if r.isAvailable {
                            ForEach(r.targets) { t in MenuRowView(row: t, indent: true) { tap(t) } }
                        }
                    }
                }
            }
        }
        .sheet(item: $amountRow) { r in AmountSheet(controller: controller, row: r) }
    }

    private func tap(_ r: MenuRow) {
        if let a = r.action { controller.perform(a) } else if r.amount != nil { amountRow = r }
    }
}

// MARK: Amount sheet (all integers: amounts are in thousands of dollars, as the engine uses)

struct AmountSheet: View {
    let controller: GameController
    let row: MenuRow
    @Environment(\.dismiss) private var dismiss
    @State private var value = 0
    @State private var text = ""
    @FocusState private var focused: Bool

    private var range: ClosedRange<Int> { row.amount?.range ?? 0...0 }
    private var step: Int { max(1, min(500, (range.upperBound - range.lowerBound) / 10)) }
    /// What the field text parses to (ASCII digits only, at most 18 so Int cannot overflow), else nil.
    private var parsed: Int? {
        guard !text.isEmpty, text.count <= 18, text.allSatisfy({ $0 >= "0" && $0 <= "9" }) else { return nil }
        return Int(text)
    }
    /// Confirm submits exactly `parsed`, so validity depends on the field text, never on `value`.
    private var valid: Bool { row.amount?.range != nil && parsed.map { range.contains($0) } == true }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(row.title)
                    if let spec = row.amount {
                        Text("Allowed: \(spec.rangeText)").font(.footnote).foregroundStyle(.secondary)
                    }
                    if row.amount?.range != nil {
                        Text("Exact: \(Exact.money(range.lowerBound)) to \(Exact.money(range.upperBound))")
                            .font(.footnote).foregroundStyle(.secondary)
                            .accessibilityIdentifier("amount.exactRange")
                    }
                }
                Section("Amount (thousands of dollars)") {
                    Stepper(value: $value, in: range, step: step) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Fmt.money(value)).monospacedDigit().accessibilityIdentifier("amount.value")
                            Text(Exact.money(value)).font(.footnote).foregroundStyle(.secondary)
                                .monospacedDigit().accessibilityIdentifier("amount.exact")
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(Fmt.spokenMoney(value)), exactly \(Exact.spoken(value))")
                    }
                    .accessibilityIdentifier("amount.stepper")
                    TextField("Amount", text: $text)
                        .keyboardType(.numberPad)
                        .focused($focused)
                        .accessibilityIdentifier("amount.field")
                        .accessibilityLabel("Amount in thousands of dollars")
                    AdaptiveStack {
                        chip("Min", id: "min", range.lowerBound)
                        chip("Half", id: "half", range.lowerBound + (range.upperBound - range.lowerBound) / 2)
                        chip("Max", id: "max", range.upperBound)
                    }
                    .buttonStyle(.bordered)
                    if !valid {
                        Text("Enter an amount from \(Exact.money(range.lowerBound)) to \(Exact.money(range.upperBound)).")
                            .font(.footnote).foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(row.amount.map { $0.verb.rawValue.capitalized } ?? "Amount")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("amount.cancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Confirm") { confirm() }.disabled(!valid).accessibilityIdentifier("amount.confirm")
                }
                ToolbarItem(placement: .keyboard) { Button("Done") { focused = false } }
            }
            .onAppear { set(range.lowerBound) }
            // Stepper moved: resync the field (unless it already shows this value, e.g. "007").
            .onChange(of: value) { _, v in if parsed != v { text = String(v) } }
            // Typing: keep ASCII digits only; never clamp. Only an in-range value is mirrored to the stepper.
            .onChange(of: text) { _, t in
                let digits = t.filter { $0 >= "0" && $0 <= "9" }
                if digits != t { text = digits; return }
                if let v = parsed, range.contains(v), v != value { value = v }
            }
        }
        .presentationDetents([.large])
    }

    private func chip(_ title: String, id: String, _ v: Int) -> some View {
        Button(title) { set(v) }
            .accessibilityLabel("\(title), \(Exact.spoken(v))")
            .accessibilityIdentifier("amount.chip.\(id)")
    }

    private func set(_ v: Int) { value = v; text = String(v) }

    private func confirm() {
        guard valid, let amount = parsed, let verb = row.amount?.verb else { return }
        switch verb {
        case .borrow: controller.perform(.borrow(amount))
        case .repay: controller.perform(.repay(amount))
        case .lobby: controller.perform(.lobby(amount))
        }
        dismiss()
    }
}
