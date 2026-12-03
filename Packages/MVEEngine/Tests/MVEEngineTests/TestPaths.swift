import Foundation

/// Locates the repo root: env MVE_REPO_ROOT, else five path components above this file
/// (.../Packages/MVEEngine/Tests/MVEEngineTests/TestPaths.swift).
enum TestPaths {
    static let repoRoot: URL = {
        if let env = ProcessInfo.processInfo.environment["MVE_REPO_ROOT"], !env.isEmpty {
            return URL(fileURLWithPath: env, isDirectory: true)
        }
        var url = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { url.deleteLastPathComponent() }
        return url
    }()

    static var packageRoot: URL { repoRoot.appendingPathComponent("Packages/MVEEngine", isDirectory: true) }
    static var sources: URL { packageRoot.appendingPathComponent("Sources", isDirectory: true) }
    static var fixtures: URL { packageRoot.appendingPathComponent("Fixtures", isDirectory: true) }
    static var refDir: URL { repoRoot.appendingPathComponent("tools/mve_ref", isDirectory: true) }

    static func fixture(_ name: String) throws -> Data {
        try Data(contentsOf: fixtures.appendingPathComponent(name))
    }

    static func jsonFixture(_ name: String) throws -> Any {
        try JSONSerialization.jsonObject(with: fixture(name))
    }

    static func swiftFiles(in dir: URL) -> [URL] {
        guard let en = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return (en.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
            .sorted { $0.path < $1.path }
    }
}
