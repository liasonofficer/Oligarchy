import PlutocracyCore
import SwiftUI

struct DashboardView: View {
    let model: DashboardModel

    var body: some View {
        List {
            Section("Quarter \(model.quarter) of \(model.quarters), \(model.phase)") {
                row("Cash", model.cashText, label: model.labels.cash)
                row("Debt", model.debtText, label: model.labels.debt)
                row("Credit limit", model.dMaxText, label: model.labels.dMax)
                row("Influence", "\(model.influence)", label: model.labels.influence)
                row("Net worth", model.scoreText, label: model.labels.score)
                Text(model.apLine).font(.footnote).foregroundStyle(.secondary)
            }
            Section("Heat") {
                HeatGauge(heat: model.heat, limit: model.indictHeat)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.labels.heat)
                Text(model.indictLine)
                Text(model.dojLine).accessibilityLabel(model.labels.doj)
                if let note = model.agShiftNote { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
            if !model.activeEffects.isEmpty {
                Section("Active effects") {
                    ForEach(model.activeEffects, id: \.self) { Text($0) }
                }
            }
            Section("Firms") {
                ForEach(model.firms) { f in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(f.name).font(.headline)
                            Spacer()
                            Text(f.status).font(.caption).foregroundStyle(f.seats >= 2 ? Color.accentColor : Color.secondary)
                        }
                        Text("Share \(f.share), seats \(f.seatsText), value \(f.valueText), \(f.stance)")
                            .font(.footnote).foregroundStyle(.secondary)
                        if !f.timers.isEmpty { Text(f.timersText).font(.caption).foregroundStyle(.secondary) }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Section("Offices") {
                ForEach(model.offices) { o in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(o.name).font(.headline)
                        Text(o.detail).font(.footnote).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .listStyle(.insetGrouped)
    }

    private func row(_ title: String, _ value: String, label: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value).foregroundStyle(.secondary).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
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
        guard limit > 0 else { return .green }
        if heat * 4 >= limit * 3 { return .red }
        if heat * 2 >= limit { return .orange }
        return .green
    }

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<segments, id: \.self) { i in
                RoundedRectangle(cornerRadius: 2)
                    .fill(i < filled ? tint : Color(.systemFill))
                    .frame(height: 12)
            }
        }
    }
}
