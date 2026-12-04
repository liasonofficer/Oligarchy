import PlutocracyCore
import SwiftUI

struct StartView: View {
    let controller: GameController
    let history: FileRunHistoryStore
    let info: StartInfo
    @State private var showHowTo = false
    @State private var hasSave = false
    @State private var runCount = 0

    var body: some View {
        NavigationStack {
            List {
                if let code = info.restoreFailureCode {
                    Section {
                        Label("Your saved run could not be restored (\(code)).", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.orange)
                    }
                }
                Section {
                    if hasSave {
                        Button("Resume") { controller.resume() }
                            .accessibilityIdentifier("start.resume")
                    }
                    Button("New Run") { controller.newRun() }
                        .accessibilityIdentifier("start.newRun")
                    Button("How to play") { showHowTo = true }
                        .accessibilityIdentifier("start.howTo")
                }
                Section("Run history") {
                    Text(runCount == 1 ? "1 run recorded" : "\(runCount) runs recorded")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Plutocracy")
            .sheet(isPresented: $showHowTo) {
                NavigationStack {
                    Text("How to play is coming soon.").padding()
                        .navigationTitle("How to play")
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showHowTo = false } } }
                }
            }
            .onAppear(perform: refresh)
        }
    }

    private func refresh() {
        runCount = (try? history.records().count) ?? 0
        hasSave = FileManager.default.fileExists(atPath: history.url.deletingLastPathComponent()
            .appendingPathComponent("current.save").path)
    }
}
