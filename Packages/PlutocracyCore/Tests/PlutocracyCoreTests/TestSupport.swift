import Foundation
import MVEEngine
import XCTest
@testable import PlutocracyCore

struct Game {
    let name: String
    let seed: UInt64
    let actions: [Action]       // accepted rows only
}

enum Fixtures {
    static let packages: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let covx: URL = packages.appendingPathComponent("MVEEngine/Fixtures/covx")

    private struct Row: Decodable {
        let action: [JSONScalar]
        let rejected: String
    }

    static func names() -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: covx.path)) ?? []).filter { $0.hasSuffix(".jsonl") }.sorted()
    }

    static func game(_ name: String) throws -> Game {
        let parts = name.replacingOccurrences(of: ".jsonl", with: "").split(separator: "_")
        let seed = try XCTUnwrap(UInt64(parts[2]))
        let text = try String(contentsOf: covx.appendingPathComponent(name), encoding: .utf8)
        var actions: [Action] = []
        for line in text.split(separator: "\n") {
            let row = try JSONDecoder().decode(Row.self, from: Data(line.utf8))
            if !row.rejected.isEmpty { continue }
            actions.append(try XCTUnwrap(Action.parse(row.action)))
        }
        return Game(name: name, seed: seed, actions: actions)
    }

    /// First covx game (by name) with an advance whose events contain a DOJ hit; returns the game and the index
    /// of that advance in `actions`. Public API only.
    static func dojHitGame() throws -> (Game, Int) {
        for n in names() {
            let g = try game(n)
            var s = GameSession(seed: g.seed)
            for (i, a) in g.actions.enumerated() {
                let (next, r) = s.applying(a)
                guard case .accepted(let ev) = r else { break }
                s = next
                if a == .advance || a == .endActions,
                   ev.contains(where: { if case .dojRoll(_, _, true) = $0 { return true } else { return false } }) {
                    return (g, i)
                }
            }
        }
        throw XCTSkip("no covx game with a DOJ hit")
    }

    /// First covx game that ends in runOver.
    static func runOverGame() throws -> Game {
        for n in names() {
            let g = try game(n)
            var s = GameSession(seed: g.seed)
            for a in g.actions { s = s.applying(a).0 }
            if s.state.phase == .runOver { return g }
        }
        throw XCTSkip("no covx game reaches runOver")
    }
}

func tempDir() -> URL {
    let u = FileManager.default.temporaryDirectory.appendingPathComponent("plutocore-\(UUID().uuidString)")
    return u
}

/// Records the order of store operations next to controller publication.
final class SpyStore: SaveStore {
    let inner: SaveStore
    var log: [String] = []
    var onCommit: (() -> Void)?
    init(_ inner: SaveStore) { self.inner = inner }
    func load() throws -> Data? { try inner.load() }
    func commit(_ text: String) throws {
        onCommit?()
        try inner.commit(text)
        log.append("commit")
    }
    func deleteCurrent() throws { try inner.deleteCurrent(); log.append("delete") }
    func quarantineCurrent() throws { try inner.quarantineCurrent(); log.append("quarantine") }
}

@MainActor
func makeController(
    _ store: SaveStore, history: RunHistoryStore = MemoryRunHistoryStore(), seed: UInt64 = 7, clock: Int = 1_700_000_000
) -> GameController {
    GameController(store: store, history: history, seedProvider: { seed }, clock: { clock })
}

/// Plays `actions` through the controller, dismissing summaries as needed. Returns false if input was refused.
@MainActor
@discardableResult
func play(_ c: GameController, _ actions: ArraySlice<Action>) -> Bool {
    for a in actions {
        if case .quarterSummary = c.screen { c.dismissSummary() }
        let before = c.actionCount
        c.perform(a)
        if c.actionCount != before + 1 { return false }
    }
    return true
}
