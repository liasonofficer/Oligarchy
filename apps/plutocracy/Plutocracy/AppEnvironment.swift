import Foundation
import PlutocracyCore

/// Owns the stores and the controller. Views only ever see the controller and the history store.
@MainActor
final class AppEnvironment {
    let controller: GameController
    let history: FileRunHistoryStore

    init(controller: GameController, history: FileRunHistoryStore) {
        self.controller = controller
        self.history = history
    }

    static func make() -> AppEnvironment {
        let fm = FileManager.default
        var base = (try? fm.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
            ?? fm.temporaryDirectory
        base.appendPathComponent("Plutocracy", isDirectory: true)

        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-uiTestResetStore") {
            try? fm.removeItem(at: base)
            UserDefaults.standard.removeObject(forKey: "plutocracy.runDisplayMode")
        }
        #endif

        prepareDirectory(base)
        let store = FileSaveStore(directory: base)
        let history = FileRunHistoryStore(url: base.appendingPathComponent("history.json"))

        #if DEBUG
        if let i = args.firstIndex(of: "-uiTestSeed"), i + 1 < args.count, let seed = UInt64(args[i + 1]) {
            return AppEnvironment(
                controller: GameController(store: store, history: history, seedProvider: { seed }),
                history: history)
        }
        #endif
        return AppEnvironment(controller: GameController(store: store, history: history), history: history)
    }

    /// Creates the store directory, excludes it from iCloud/iTunes backup (the save is replaced by rename on
    /// every commit, so the flag lives on the directory, which covers the save, history and quarantine) and
    /// sets file protection to "complete until first user authentication" for it and its future files.
    private static func prepareDirectory(_ dir: URL) {
        let fm = FileManager.default
        try? fm.createDirectory(
            at: dir, withIntermediateDirectories: true,
            attributes: [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication])
        try? fm.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                              ofItemAtPath: dir.path)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        var d = dir
        try? d.setResourceValues(values)
    }
}
