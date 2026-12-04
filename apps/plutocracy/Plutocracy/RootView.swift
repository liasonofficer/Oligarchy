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
                StubView(title: controller.legal.flatMap(EventCardModel.init)?.title ?? "Event")
            }
        case .finance:
            RunScaffold(controller: controller) {
                StubView(title: controller.legal.flatMap { l in
                    controller.snapshot.flatMap { FinanceMenuModel(l, state: $0) }
                }?.header ?? "Finance")
            }
        case .actions:
            RunScaffold(controller: controller) {
                StubView(title: controller.legal.flatMap { l in
                    controller.snapshot.flatMap { ActionsMenuModel(l, state: $0) }
                }?.header ?? "Actions")
            }
        case .quarterSummary:
            RunScaffold(controller: controller) {
                StubView(title: controller.summary.map { QuarterSummaryModel($0).title } ?? "Quarter summary")
            }
        case .runOver:
            StubView(title: controller.snapshot.map { RunOverModel($0).headline } ?? "Run over")
        case .error(let code):
            StubView(title: "Error: \(code)")
        }
    }
}

/// Dashboard on top, the phase view below. V8 replaces the stubs.
struct RunScaffold<Content: View>: View {
    let controller: GameController
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            if let s = controller.snapshot {
                DashboardView(model: DashboardModel(s))
            }
            content()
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
