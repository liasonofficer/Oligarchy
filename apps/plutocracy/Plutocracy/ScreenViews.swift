import PlutocracyCore
import SwiftUI

/// Exact money for the amount sheet: money is held in thousands of dollars, so 1 shows as "$1k", never "$0.00M".
enum Exact {
    static func money(_ k: Int) -> String { "$" + Fmt.int(k) + "k" }
    static func spoken(_ k: Int) -> String { Fmt.int(k) + (k == 1 ? " thousand dollar" : " thousand dollars") }
}

/// Lays items out in a row, or stacked when the text size is an accessibility size (so numbers never truncate).
struct AdaptiveStack<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var size
    @ViewBuilder var content: () -> Content

    var body: some View {
        if size.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 2, content: content)
        } else {
            HStack(content: content)
        }
    }
}

/// A title with a value. Side by side normally, stacked at accessibility sizes. One element with a spoken label.
struct KeyValueRow: View {
    @Environment(\.dynamicTypeSize) private var size
    let title: String
    let value: String
    let label: String
    var id: String?
    var valueColor: Color = Theme.Palette.textSecondary

    var body: some View {
        Group {
            if size.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(title)
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Text(value)
                        .font(Theme.Typography.number)
                        .foregroundStyle(valueColor)
                }
            } else {
                HStack(spacing: Theme.Spacing.m) {
                    Text(title)
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                    Spacer()
                    Text(value)
                        .font(Theme.Typography.number)
                        .foregroundStyle(valueColor)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier(id ?? "")
    }
}

// MARK: Quarter summary

struct SummaryView: View {
    let controller: GameController
    let model: QuarterSummaryModel

    var body: some View {
        List {
            Section {
                Text(model.title).font(.headline).accessibilityIdentifier("summary.title")
            }
            if !model.shareChanges.isEmpty {
                Section("Market shares") {
                    ForEach(model.shareChanges, id: \.firm) { c in
                        Text(c.text)
                            .accessibilityLabel("\(c.firm) share went from \(c.before) to \(c.after)")
                    }
                }
            }
            Section("Firm profit this quarter") {
                ForEach(Array(model.profits.enumerated()), id: \.offset) { _, p in Text(p) }
                if !model.retainersPaid.isEmpty {
                    Text("Retainers paid: " + model.retainersPaid.joined(separator: ", "))
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Your position") {
                Text(model.cashLine).accessibilityLabel(
                    "Cash went from \(Fmt.spokenMoney(model.cashBefore)) to \(Fmt.spokenMoney(model.cashAfter)). "
                        + "Debt went from \(Fmt.spokenMoney(model.debtBefore)) to \(Fmt.spokenMoney(model.debtAfter))")
                    .accessibilityIdentifier("summary.cash")
                Text(model.heatLine).accessibilityLabel(
                    "Antitrust Risk went from \(model.heatBefore) to \(model.heatAfter)")
                    .accessibilityIdentifier("summary.heat")
                Text("Net worth score S: \(Fmt.money(model.score))")
                    .accessibilityLabel("Net worth score S, \(Fmt.spokenMoney(model.score))")
                    .accessibilityIdentifier("summary.score")
            }
            if !model.eventLines.isEmpty {
                Section("What else happened") {
                    ForEach(Array(model.eventLines.enumerated()), id: \.offset) { _, l in Text(l) }
                }
            }
            if let l = model.indictmentLine {
                Section { Text(l).foregroundStyle(.red) }
            }
            Section {
                Button("Continue") { controller.dismissSummary() }.accessibilityIdentifier("summary.continue")
            }
        }
    }
}

// MARK: Run over

struct RunOverView: View {
    let controller: GameController
    let model: RunOverModel

    var body: some View {
        List {
            Section {
                Text(model.headline).font(.title2.bold()).accessibilityIdentifier("runover.headline")
                Text(model.scoreText)
                    .font(.headline)
                    .accessibilityLabel("Final score, \(Fmt.spokenMoney(model.score))")
                    .accessibilityIdentifier("runover.score")
                Text(model.finalPosition).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("runover.position")
            }
            Section("Role-bot medians (\(model.yardstickNote))") {
                ForEach(model.yardsticks, id: \.bot) { y in
                    Text("\(y.label): \(Fmt.money(y.median))")
                        .monospacedDigit()
                        .accessibilityLabel("\(y.label) bot median, \(Fmt.spokenMoney(y.median))")
                        .accessibilityIdentifier("runover.yardstick.\(y.bot)")
                }
                Text(model.comparison).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("runover.comparison")
            }
            Section {
                Button("Back to start") { controller.returnToStart() }.accessibilityIdentifier("runover.back")
            }
        }
    }
}

// MARK: History

struct HistoryView: View {
    let history: FileRunHistoryStore
    @State private var model = HistoryModel([])
    @State private var failed = false

    var body: some View {
        List {
            if failed {
                Text("Run history could not be read.").foregroundStyle(.orange)
            } else if model.rows.isEmpty {
                Text(model.emptyText).accessibilityIdentifier("history.empty")
            } else {
                if let best = model.bestScoreText {
                    Section {
                        Text("Best finished run: \(best)").accessibilityIdentifier("history.best")
                    }
                }
                Section("Runs, newest first") {
                    ForEach(model.rows) { r in
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(r.scoreText), \(r.status)").font(.headline)
                            Text("\(r.date), \(r.quarterText)").font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(r.accessibilityLabel)
                        .accessibilityIdentifier("history.row")
                    }
                }
            }
        }
        .navigationTitle("Run history")
        .onAppear {
            do { model = HistoryModel(try history.records()); failed = false } catch { failed = true }
        }
    }
}

// MARK: How to play

struct HowToPlayView: View {
    @Environment(\.dismiss) private var dismiss

    private let paragraphs: [(String, String)] = [
        ("Goal", "Build the highest net worth you can over 12 quarters. Your final score is your net worth."),
        ("Each quarter", "An event card (pick an option), then Finance (borrow, repay, set stances, retainers), "
            + "then Actions (buy seats, lobby, hold offices, spin the press). Then end the quarter and the market settles."),
        ("Firms and control", "You control a firm once you hold 2 of its 3 seats. Controlled firms are the ones you steer."),
        ("Antitrust Risk", "Aggressive moves raise it. High risk invites a Justice Department probe, and reaching the "
            + "limit means you are indicted and the run ends."),
        ("Debt", "You can borrow up to your credit limit. If you cannot cover your debt, you go bankrupt and the run ends."),
        ("Greyed rows", "A greyed row cannot be used right now. It says why, underneath."),
        ("After the run", "Your score is shown next to three bot medians. They are yardsticks, not targets."),
    ]

    var body: some View {
        NavigationStack {
            List {
                ForEach(paragraphs, id: \.0) { p in
                    Section(p.0) { Text(p.1) }
                }
            }
            .navigationTitle("How to play")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("howto.done")
                }
            }
        }
        .accessibilityIdentifier("howto.sheet")
    }
}

// MARK: Error

struct ErrorView: View {
    let controller: GameController
    let code: String
    @State private var confirmNew = false

    var body: some View {
        List {
            Section {
                Label("Something went wrong", systemImage: "exclamationmark.triangle")
                    .font(.headline).foregroundStyle(.orange)
                Text("Error code: \(code)")
                    .accessibilityIdentifier("error.code")
                Text("Your run was not changed by this error.").font(.footnote).foregroundStyle(.secondary)
            }
            Section {
                Button("Retry") { controller.dismissError() }.accessibilityIdentifier("error.retry")
                Button("Start a new run", role: .destructive) { confirmNew = true }
                    .accessibilityIdentifier("error.newRun")
            }
        }
        .confirmationDialog("Abandon this run?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Abandon run and start new", role: .destructive) { controller.newRun() }
                .accessibilityIdentifier("error.newRun.confirm")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your current run will be abandoned and cannot be resumed.")
        }
    }
}
