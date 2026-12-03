import XCTest
import Foundation

/// Source lints (spec U19 and plan SD7) plus scaffold sanity checks.
final class LintTests: XCTestCase {

    // MARK: lint engine (pure, so the self-test can feed it injected strings)

    /// Removes `//` comments, `/* */` comments and string literals, keeping newlines.
    static func strip(_ src: String) -> String {
        let c = Array(src.unicodeScalars)
        var out = String.UnicodeScalarView()
        var i = 0
        while i < c.count {
            if c[i] == "/" && i + 1 < c.count && c[i + 1] == "/" {
                while i < c.count && c[i] != "\n" { i += 1 }
            } else if c[i] == "/" && i + 1 < c.count && c[i + 1] == "*" {
                i += 2
                while i + 1 < c.count && !(c[i] == "*" && c[i + 1] == "/") {
                    if c[i] == "\n" { out.append("\n") }
                    i += 1
                }
                i += 2
            } else if c[i] == "\"" {
                i += 1
                while i < c.count && c[i] != "\"" {
                    if c[i] == "\\" { i += 1 }
                    i += 1
                }
                i += 1
            } else {
                out.append(c[i])
                i += 1
            }
        }
        return String(out)
    }

    static func matches(_ pattern: String, in text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static let allowDivision: Set<String> = ["Arith.swift", "SplitMix64.swift"]
    static let allowWrapping: Set<String> = ["SplitMix64.swift"]
    static let allowFoundation: Set<String> = ["StateHash.swift"]

    /// SD7 lint for one file; returns human-readable problems.
    static func lintSource(name: String, text: String) -> [String] {
        let code = strip(text)
        var problems: [String] = []
        func ban(_ label: String, _ pattern: String) {
            if matches(pattern, in: code) { problems.append("\(name): \(label)") }
        }
        ban("UI import", #"import\s+(UIKit|SwiftUI|AppKit)"#)
        ban("Date(", #"\bDate\s*\("#)
        ban("UUID(", #"\bUUID\s*\("#)
        ban("random", "random")
        ban("shuffled(", #"shuffled\s*\("#)
        ban("Set<", #"\bSet\s*<"#)
        ban("Dictionary<", #"\bDictionary\s*<"#)
        ban("hashValue", "hashValue")
        ban("Decimal", #"\bDecimal\b"#)
        ban("NSNumber", #"\bNSNumber\b"#)
        if !allowFoundation.contains(name) {
            ban("Foundation/CryptoKit import", #"import\s+(Foundation|CryptoKit)"#)
        }
        if !allowWrapping.contains(name) {
            ban("wrapping operator", #"&[+\-*]|&<<|&>>"#)
        }
        if !allowDivision.contains(name) {
            ban("division or remainder operator", #"[/%]"#)
        }
        return problems
    }

    // MARK: tests

    /// U19: `grep -rE "Double|Float|sqrt\(" Packages/MVEEngine/Sources` returns 0 matches.
    func testU19_noFloatingPointInSources() throws {
        let files = TestPaths.swiftFiles(in: TestPaths.sources)
        XCTAssertFalse(files.isEmpty, "no Swift sources found under \(TestPaths.sources.path)")
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(Self.matches(#"Double|Float|sqrt\("#, in: text),
                           "U19: floating point token in \(file.lastPathComponent)")
        }
    }

    func testSD7_determinismLintCleanTree() throws {
        let files = TestPaths.swiftFiles(in: TestPaths.sources)
        XCTAssertFalse(files.isEmpty)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            let problems = Self.lintSource(name: file.lastPathComponent, text: text)
            XCTAssertEqual(problems, [], "lint problems")
        }
    }

    func testLintSelfTest_flagsInjectedViolations() {
        XCTAssertTrue(Self.matches(#"Double|Float|sqrt\("#, in: "let x: Double = 1"))
        XCTAssertTrue(Self.matches(#"Double|Float|sqrt\("#, in: "let y = sqrt(4)"))
        let bad: [(String, String)] = [
            ("let x: Double = 1", "Double is caught by U19, not SD7; use another probe below"),
            ("let q = a / b", "division"),
            ("let q = a/b", "division without spaces"),
            ("x /= 2", "division assign"),
            ("let r = a % b", "remainder"),
            ("let s: Set<Int> = []", "Set"),
            ("let d: Dictionary<Int, Int> = [:]", "Dictionary"),
            ("let r = Int.random(in: 0..<3)", "random"),
            ("let t = Date()", "Date"),
            ("let u = UUID()", "UUID"),
            ("import SwiftUI", "UI import"),
            ("import Foundation", "Foundation outside StateHash"),
            ("let w = a &+ b", "wrapping outside SplitMix64"),
            ("let h = x.hashValue", "hashValue"),
            ("let a = xs.shuffled()", "shuffled"),
        ]
        for (src, why) in bad where !src.contains("Double") {
            XCTAssertFalse(Self.lintSource(name: "Other.swift", text: src).isEmpty, "not flagged: \(why)")
        }
        // Allowed places stay clean.
        XCTAssertEqual(Self.lintSource(name: "Arith.swift", text: "let q = a / b"), [])
        XCTAssertEqual(Self.lintSource(name: "SplitMix64.swift", text: "let w = a &+ b\nlet r = a % b"), [])
        XCTAssertEqual(Self.lintSource(name: "StateHash.swift", text: "import Foundation\nimport CryptoKit"), [])
        // Comments and string literals are ignored; real code after them is not.
        XCTAssertEqual(Self.lintSource(name: "Other.swift", text: "// a / b and Set<Int> and random\nlet x = 1"), [])
        XCTAssertEqual(Self.lintSource(name: "Other.swift", text: "/* a % b */ let s = \"a / b\""), [])
        XCTAssertFalse(Self.lintSource(name: "Other.swift", text: "// ok\nlet q = a / b").isEmpty)
    }

    func testIntIs64Bit() {
        XCTAssertEqual(Int.bitWidth, 64)
    }

    func testGoldenDirs() throws {
        for dir in ["golden", "golden_spec_v2"] {
            let url = TestPaths.refDir.appendingPathComponent(dir, isDirectory: true)
            let names = try FileManager.default.contentsOfDirectory(atPath: url.path)
            XCTAssertEqual(names.filter { $0.hasSuffix(".jsonl") }.count, 600, "\(dir) should hold 600 .jsonl files")
        }
    }
}
