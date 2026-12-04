import PlutocracyCore
import SwiftUI

@main
struct PlutocracyApp: App {
    @State private var env = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            RootView(controller: env.controller, history: env.history)
                .task { env.controller.resume() }
        }
    }
}
