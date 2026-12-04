import Foundation
import MVEEngine
import XCTest
@testable import PlutocracyCore

/// Source lints over Packages/PlutocracyCore/Sources (plan section 6 V5 (f) and section 11).
final class LintTests: XCTestCase {
    private var sources: [(String, String)] {
        let root = Fixtures.packages.appendingPathComponent("PlutocracyCore/Sources")
        let en = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
        var out: [(String, String)] = []
        for case let u as URL in en where u.pathExtension == "swift" {
            out.append((u.lastPathComponent, (try? String(contentsOf: u, encoding: .utf8)) ?? ""))
        }
        return out
    }

    private func hits(_ pattern: String) -> [String] {
        let re = try! NSRegularExpression(pattern: pattern)
        var found: [String] = []
        for (name, text) in sources {
            for (i, line) in text.components(separatedBy: "\n").enumerated()
            where re.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil {
                found.append("\(name):\(i + 1): \(line)")
            }
        }
        return found
    }

    func testSourcesAreFound() { XCTAssertGreaterThanOrEqual(sources.count, 6) }

    func testNoFloatingPointTypes() { XCTAssertEqual(hits("\\b(Double|Float|CGFloat|Float80)\\b"), []) }

    func testNoSwiftUI() { XCTAssertEqual(hits("import\\s+SwiftUI"), []) }

    func testNoMutatingApplyCall() { XCTAssertEqual(hits("\\.apply\\s*\\("), []) }

    func testNoPublicMemberMentionsGameSession() {
        XCTAssertEqual(hits("\\bpublic\\b.*\\bGameSession\\b"), [])
        // Multi-line declarations: no public member's type may be GameSession either.
        XCTAssertEqual(hits("\\bGameSession\\b").filter { !$0.contains("private") && !$0.contains("//") &&
            !$0.contains("func ") && !$0.contains("let (") && !$0.contains("guard") && !$0.contains("let s ") &&
            !$0.contains("case .success")}, [])
    }

    @MainActor
    func testControllerReflectionExposesNoSession() {
        let c = GameController(store: MemorySaveStore(), history: MemoryRunHistoryStore(), seedProvider: { 1 })
        c.newRun()
        let m = Mirror(reflecting: c)
        for child in m.children where "\(type(of: child.value))".contains("GameSession") {
            XCTAssertTrue(["session", "_session"].contains(child.label ?? ""), "unexpected \(child.label ?? "?")")
        }
        // Everything the controller publishes is plain data, not a session.
        XCTAssertFalse("\(type(of: c.snapshot as Any))".contains("GameSession"))
        XCTAssertFalse("\(type(of: c.legal as Any))".contains("GameSession"))
    }
}
