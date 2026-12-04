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
        case .event:
            RunScaffold(controller: controller) {
                if let m = controller.legal.flatMap(EventCardModel.init) {
                    EventView(controller: controller, model: m)
                }
            }
        case .finance:
            RunScaffold(controller: controller) {
                if let l = controller.legal, let s = controller.snapshot, let m = FinanceMenuModel(l, state: s) {
                    FinanceView(controller: controller, model: m)
                }
            }
        case .actions:
            RunScaffold(controller: controller) {
                if let l = controller.legal, let s = controller.snapshot, let m = ActionsMenuModel(l, state: s) {
                    ActionsView(controller: controller, model: m)
                }
            }
        case .quarterSummary:
            RunScaffold(controller: controller) {
                if let r = controller.summary {
                    SummaryView(controller: controller, model: QuarterSummaryModel(r))
                }
            }
        case .runOver:
            StubView(title: controller.snapshot.map { RunOverModel($0).headline } ?? "Run over")
        case .error(let code):
            StubView(title: "Error: \(code)")
        }
    }
}

/// Status strip on top (tap for the full dashboard sheet), the phase view below.
struct RunScaffold<Content: View>: View {
    let controller: GameController
    @ViewBuilder var content: () -> Content
    @State private var showDashboard = false

    var body: some View {
        VStack(spacing: 0) {
            if let s = controller.snapshot {
                StatusStrip(model: DashboardModel(s), showDashboard: $showDashboard)
            }
            content()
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
        }
    }
}

struct StubView: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding()
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("stub.title")
    }
}
