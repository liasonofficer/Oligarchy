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
