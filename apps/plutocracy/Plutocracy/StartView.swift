import PlutocracyCore
import SwiftUI

struct StartView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let controller: GameController
    let history: FileRunHistoryStore
    let info: StartInfo

    @State private var showHowTo = false
    @State private var selectedObject: OfficeObject?
    @State private var activeBriefing: OfficeObject?
    @State private var focusRequestID = 0
    @State private var resetPanRequestID = 0
    @State private var hasSave = false
    @State private var runCount = 0

    var body: some View {
        NavigationStack {
            Group {
                if dynamicTypeSize >= .xxxLarge {
                    accessibleLayout
                } else {
                    GeometryReader { geo in
                        if geo.size.width > geo.size.height {
                            landscapeLayout
                        } else {
                            portraitLayout
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .sheet(isPresented: $showHowTo) { HowToPlayView() }
            .sheet(item: $activeBriefing) { obj in OfficeObjectBriefingSheet(object: obj) }
            .onChange(of: activeBriefing) { _, newValue in
                if newValue == nil {
                    selectedObject = nil
                    resetPanRequestID += 1
                }
            }
            .onAppear(perform: refresh)
        }
        .tint(Theme.Palette.accent)
    }

    // MARK: Portrait layout (pannable isometric office + bottom walnut-brass command dock)

    private var portraitLayout: some View {
        ZStack(alignment: .bottom) {
            OfficeDioramaView(
                selected: selectedObject,
                focusObject: selectedObject,
                focusRequestID: focusRequestID,
                resetPanRequestID: resetPanRequestID,
                showHints: true,
                interactive: true
            ) { obj in
                selectedObject = obj
                focusRequestID += 1
                activeBriefing = obj
            }
            .ignoresSafeArea(edges: .horizontal)
            .accessibilitySortPriority(1)

            LinearGradient(
                stops: [
                    .init(color: Color.clear, location: 0),
                    .init(color: Color.clear, location: 0.56),
                    .init(color: Theme.Palette.dioramaCanvas.opacity(Theme.Opacity.scrimMid), location: 0.78),
                    .init(color: Theme.Palette.dioramaCanvas, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
            .ignoresSafeArea()
            .accessibilityHidden(true)
        }
        .background(Theme.Palette.dioramaCanvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            commandDock
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.s)
                .padding(.bottom, Theme.Spacing.m)
                .background(Theme.Palette.dioramaCanvas.opacity(Theme.Opacity.overlayGlass))
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                        .frame(height: Theme.Stroke.hairline)
                }
                .accessibilitySortPriority(10)
        }
    }

    // MARK: Landscape layout (side-by-side isometric diorama + command rail)

    private var landscapeLayout: some View {
        HStack(spacing: 0) {
            OfficeDioramaView(
                selected: selectedObject,
                focusObject: selectedObject,
                focusRequestID: focusRequestID,
                resetPanRequestID: resetPanRequestID,
                showHints: true,
                interactive: true
            ) { obj in
                selectedObject = obj
                focusRequestID += 1
                activeBriefing = obj
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .trailing) {
                Rectangle()
                    .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                    .frame(width: Theme.Stroke.hairline)
            }
            .accessibilitySortPriority(1)

            ScrollView {
                commandDock
                    .padding(Theme.Spacing.l)
            }
            .frame(width: 310) // layout
            .background(Theme.Palette.dioramaCanvas)
            .accessibilitySortPriority(10)
        }
        .background(Theme.Palette.dioramaCanvas.ignoresSafeArea())
    }

    // MARK: AX5-safe plain scrollable layout

    private var accessibleLayout: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                commandDock
                    .accessibilitySortPriority(10)

                OfficeDioramaView(showHints: false, interactive: false)
                    .frame(height: Theme.Metrics.dioramaCompact)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.medium)
                            .stroke(Theme.Palette.borderBrass, lineWidth: Theme.Stroke.hairline)
                    )
                    .accessibilityHidden(true)
            }
            .padding(Theme.Spacing.l)
        }
        .background(Theme.Palette.dioramaCanvas.ignoresSafeArea())
    }

    // MARK: Command dock (all contract identifiers live here)

    private var commandDock: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.ml) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Plutocracy")
                    .font(Theme.Typography.display)
                    .foregroundStyle(Theme.Palette.overlayText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilitySortPriority(100)
                Text("Hold and drag the office to explore. Tap any object to inspect it.")
                    .font(Theme.Typography.caption)
                    .foregroundStyle(Theme.Palette.overlaySubtext)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilitySortPriority(75)
            }

            if let code = info.restoreFailureCode {
                restoreNotice(code: code)
            }

            VStack(spacing: Theme.Spacing.m) {
                if hasSave {
                    Button { controller.resume() } label: {
                        plateButton("Resume", primary: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("start.resume")
                    .accessibilitySortPriority(95)
                }

                Button { controller.newRun() } label: {
                    plateButton("New Run", primary: !hasSave)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start.newRun")
                .accessibilitySortPriority(90)
            }

            VStack(spacing: 0) {
                NavigationLink {
                    HistoryView(history: history)
                } label: {
                    HStack(spacing: Theme.Spacing.m) {
                        AdaptiveStack {
                            Text("Run history")
                                .font(Theme.Typography.headlineSerif)
                                .foregroundStyle(Theme.Palette.overlayText)
                            Spacer(minLength: Theme.Spacing.s)
                            Text(runCount == 1 ? "1 run recorded" : "\(runCount) runs recorded")
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Palette.overlaySubtext)
                                .monospacedDigit()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.right")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Palette.overlayBrass)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, Theme.Spacing.ml)
                    .frame(minHeight: Theme.Metrics.minTouchHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start.history")
                .accessibilitySortPriority(60)

                Divider()
                    .overlay(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                    .padding(.horizontal, Theme.Spacing.l)

                Button { showHowTo = true } label: {
                    HStack(spacing: Theme.Spacing.m) {
                        Text("How to play")
                            .font(Theme.Typography.headlineSerif)
                            .foregroundStyle(Theme.Palette.overlayText)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Image(systemName: "chevron.right")
                            .font(Theme.Typography.caption)
                            .foregroundStyle(Theme.Palette.overlayBrass)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, Theme.Spacing.ml)
                    .frame(minHeight: Theme.Metrics.minTouchHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("start.howTo")
                .accessibilitySortPriority(50)
            }
            .background(
                Theme.Palette.overlaySurface,
                in: RoundedRectangle(cornerRadius: Theme.Radius.medium)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium)
                    .stroke(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline), lineWidth: Theme.Stroke.hairline)
            )
        }
    }

    private func restoreNotice(code: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Rectangle()
                .fill(Theme.Palette.overlayHeatMid)
                .frame(width: Theme.Stroke.accentBar)
                .accessibilityHidden(true)
            Label("Your saved run could not be restored (\(code)).", systemImage: "exclamationmark.triangle")
                .font(Theme.Typography.subheadline)
                .foregroundStyle(Theme.Palette.overlayText)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Theme.Spacing.ml)
        .background(
            Theme.Palette.overlaySurface,
            in: RoundedRectangle(cornerRadius: Theme.Radius.medium)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium)
                .stroke(Theme.Palette.overlayHeatMid, lineWidth: Theme.Stroke.hairline)
        )
    }

    private func plateButton(_ title: String, primary: Bool) -> some View {
        Text(title)
            .font(Theme.Typography.headlineSerif)
            .foregroundStyle(primary ? Theme.Palette.dioramaCanvas : Theme.Palette.overlayText)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Theme.Metrics.minTouchHeight)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.ml)
            .background(
                primary ? Theme.Palette.overlayBrass : Theme.Palette.overlaySurface,
                in: RoundedRectangle(cornerRadius: Theme.Radius.small)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small)
                    .stroke(Theme.Palette.borderBrass, lineWidth: Theme.Stroke.hairline)
            )
    }

    private func refresh() {
        runCount = (try? history.records().count) ?? 0
        hasSave = controller.hasSave
    }
}

/// Explains what each of the 6 office objects opens during a run.
private struct OfficeObjectBriefingSheet: View {
    @Environment(\.dismiss) private var dismiss
    let object: OfficeObject

    private var detail: String {
        switch object {
        case .whiteboard:
            return "Tracks cash, debt, net worth, firm values, market shares, and your Antitrust Risk gauge."
        case .computer:
            return "Steers market stances across controlled firms: Standard, Predatory, or Gouge."
        case .folders:
            return "Holds the charters for the four competing firms where you buy board seats and build control."
        case .phone:
            return "Direct line to political offices and lobbying: Regulator, Attorney General, and Senate Chair."
        case .newspaper:
            return "Delivers each quarter's market event card and active macro effects."
        case .calendar:
            return "Marks the 12 quarters of the run and settles finance, rivals, market share, and DOJ risk."
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    HStack(spacing: Theme.Spacing.ml) {
                        Image(systemName: object.systemImage)
                            .font(Theme.Typography.title)
                            .foregroundStyle(Theme.Palette.brass)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(object.title)
                                .font(Theme.Typography.title)
                                .foregroundStyle(Theme.Palette.textPrimary)
                            Text(object.subtitle)
                                .font(Theme.Typography.subheadline)
                                .foregroundStyle(Theme.Palette.textSecondary)
                        }
                    }

                    Rectangle()
                        .fill(Theme.Palette.borderBrass.opacity(Theme.Opacity.brassHairline))
                        .frame(height: Theme.Stroke.hairline)

                    Text(detail)
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Spacing.l)
            }
            .background(Theme.Palette.background.ignoresSafeArea())
            .navigationTitle(object.title)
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
