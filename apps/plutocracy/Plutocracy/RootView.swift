import PlutocracyCore
import SwiftUI

/// Routes on controller.screen. Views get the controller and read presenter models from it; no session exists here.
struct RootView: View {
    let controller: GameController
    let history: FileRunHistoryStore

    var body: some View {
        switch controller.screen {
        case .start(let info):
            StartView(controller: controller, history: history, info: info)
        case .event, .finance, .actions, .quarterSummary:
            RunScaffold(controller: controller)
        case .runOver:
            if let s = controller.snapshot {
                RunOverView(controller: controller, model: RunOverModel(s))
            } else {
                ErrorView(controller: controller, code: "noRunState")
            }
        case .error(let code):
            ErrorView(controller: controller, code: code)
        }
    }
}

/// Status strip on top (tap for the full dashboard sheet), with the interactive office below.
struct RunScaffold: View {
    let controller: GameController
    @State private var showDashboard = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let s = controller.snapshot {
                    StatusStrip(model: DashboardModel(s), showDashboard: $showDashboard)
                }
                OfficeRunView(controller: controller, showDashboard: $showDashboard)
            }
            .background(Theme.Palette.dioramaCanvas.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.Palette.dioramaCanvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                if let s = controller.snapshot {
                    let dash = DashboardModel(s)
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showDashboard = true } label: {
                            Text("Q\(dash.quarter)/\(dash.quarters) \(dash.phase)")
                                .font(Theme.Typography.badge)
                                .foregroundStyle(Theme.Palette.overlayBrass)
                        }
                        .accessibilityHint("Opens the full dashboard")
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showDashboard = true } label: {
                            Label("Dashboard", systemImage: "chevron.down")
                                .labelStyle(.titleAndIcon)
                                .font(Theme.Typography.badge)
                                .foregroundStyle(Theme.Palette.overlayBrass)
                        }
                        .accessibilityHint("Opens the full dashboard")
                    }
                }
            }
            .sheet(isPresented: $showDashboard) {
                NavigationStack {
                    if let s = controller.snapshot {
                        DashboardView(model: DashboardModel(s))
                            .navigationTitle("Dashboard")
                            .navigationBarTitleDisplayMode(.inline)
                            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showDashboard = false } } }
                    }
                }
                .presentationBackground(Theme.Palette.background)
            }
        }
    }
}
