import XCTest
import Foundation

/// Source lints (spec U19 and plan SD7) plus scaffold sanity checks.
final class LintTests: XCTestCase {

    // MARK: lint engine (pure, so the self-test can feed it injected strings)

    /// Removes `//` and (nested) `/* */` comments and the TEXT of string literals (plain, raw `#"..."#` and
    /// multiline `"""`), keeping newlines. The code inside string interpolations `\( ... )` is kept (it is real
    /// code) and scanned recursively; each literal leaves an empty `""` placeholder behind.
    static func strip(_ src: String) -> String {
        let c = Array(src.unicodeScalars)
        var out = String.UnicodeScalarView()
        var i = 0

        func hashes(at j: Int) -> Int {
            var n = 0
            while j + n < c.count && c[j + n] == "#" { n += 1 }
            return n
        }
        func isQuote(_ j: Int) -> Bool { j < c.count && c[j] == "\"" }
        func has(_ j: Int, _ ch: Unicode.Scalar, times n: Int) -> Bool {
            for k in 0..<n where j + k >= c.count || c[j + k] != ch { return false }
            return true
        }

        // Scans code from `i`; when `inInterp`, stops after the `)` closing the interpolation.
        func scanCode(inInterp: Bool) {
            var depth = 0
            while i < c.count {
                let ch = c[i]
                if ch == "/" && i + 1 < c.count && c[i + 1] == "/" {
                    while i < c.count && c[i] != "\n" { i += 1 }
                } else if ch == "/" && i + 1 < c.count && c[i + 1] == "*" {
                    var nest = 1
                    i += 2
                    while i < c.count && nest > 0 {
                        if c[i] == "/" && i + 1 < c.count && c[i + 1] == "*" { nest += 1; i += 2 }
                        else if c[i] == "*" && i + 1 < c.count && c[i + 1] == "/" { nest -= 1; i += 2 }
                        else { if c[i] == "\n" { out.append("\n") }; i += 1 }
                    }
                } else if ch == "\"" || (ch == "#" && isQuote(i + hashes(at: i))) {
                    scanString()
                } else {
                    if inInterp {
                        if ch == "(" { depth += 1 }
                        if ch == ")" {
                            if depth == 0 { i += 1; out.append(" "); return }
                            depth -= 1
                        }
                    }
                    out.append(ch)
                    i += 1
                }
            }
        }

        func scanString() {
            let n = hashes(at: i)
            i += n + 1  // opening quote
            let multiline = has(i, "\"", times: 2)
            if multiline { i += 2 }
            out.append("\"")
            out.append("\"")
            while i < c.count {
                if c[i] == "\"" {
                    let q = multiline ? 3 : 1
                    if has(i, "\"", times: q) && has(i + q, "#", times: n) { i += q + n; return }
                    i += 1
                } else if c[i] == "\\" && has(i + 1, "#", times: n) {
                    let after = i + 1 + n
                    if after < c.count && c[after] == "(" {
                        i = after + 1
                        out.append(" ")
                        scanCode(inInterp: true)  // consumes the closing paren
                    } else {
                        i = after + 1  // an escaped character such as \" or \n
                    }
                } else {
                    if c[i] == "\n" { out.append("\n") }
                    i += 1
                }
            }
        }

        scanCode(inInterp: false)
        return String(out)
    }

    static func matches(_ pattern: String, in text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    static let allowDivision: Set<String> = ["Arith.swift", "SplitMix64.swift"]
    static let allowWrapping: Set<String> = ["SplitMix64.swift"]
    static let allowFoundation: Set<String> = ["StateHash.swift"]

    /// `[K: V]` dictionary literals and types. The key is a plain identifier/path/number/string placeholder (optionally
    /// optional-typed `K?`) directly followed by the colon, so ternaries (`[c ? a : b]`), arrays of labelled calls
    /// (`[f(x: 1)]`) and `case`/label colons outside brackets do not match.
    static let dictionaryPattern = #"\[\s*[A-Za-z_."0-9][\w.<>"]*\??\s*:\s*[^\]]+\]"#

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
        ban("Set( or Set<", #"\bSet\s*[(<]"#)
        ban("Dictionary( or Dictionary<", #"\bDictionary\s*[(<]"#)
        ban("dictionary literal or type [K: V]", dictionaryPattern)
        ban("empty dictionary literal [:]", #"\[\s*:\s*\]"#)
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

    /// Each bypass the first lint version had must now be caught (synthetic sources, one per case).
    func testLintSelfTest_catchesInterpolationRawMultilineAndCollectionBypasses() {
        let lint = { (src: String) in Self.lintSource(name: "Other.swift", text: src) }
        let bad: [(String, String)] = [
            (#"let s = "x \(a / b) y""#, "division inside interpolation"),
            (#"let s = "x \(a % b)""#, "remainder inside interpolation"),
            (#"let s = "x \(f("nested \(a / b)"))""#, "division inside nested interpolation"),
            (#"let s = "x \(g(a, (b)) / c)""#, "division after balanced parens in interpolation"),
            (##"let s = #"raw \#(a / b)"#"##, "division inside raw-string interpolation"),
            ("let s = \"\"\"\n line \\(a / b)\n\"\"\"", "division inside multiline interpolation"),
            (#"let s = "a" ; let q = a / b"#, "code after a string"),
            (##"let s = #"quote " inside"# ; let q = a / b"##, "code after a raw string containing a quote"),
            ("let s = \"\"\"\n a \" b\n\"\"\" ; let q = a / b", "code after a multiline string"),
            ("let d: [Int: Int] = [:]", "[K: V] type"),
            ("let d = [1: 2]", "dictionary literal with int key"),
            (#"let d = ["a": 1]"#, "dictionary literal with string key"),
            ("let d = [.a: 1]", "dictionary literal with leading-dot key"),
            ("let d: [String?: Int] = x", "optional key type"),
            ("let d = [:]", "empty dictionary literal"),
            ("let s = Set(xs)", "Set("),
            ("let s: Set<Int> = x", "Set<"),
            ("let d = Dictionary(grouping: xs, by: f)", "Dictionary("),
            ("let d: Dictionary<Int, Int> = x", "Dictionary<"),
            (#"let s = "\(Date())""#, "Date inside interpolation"),
            (#"let s = "\(Set(xs))""#, "Set inside interpolation"),
        ]
        for (src, why) in bad { XCTAssertFalse(lint(src).isEmpty, "not flagged: \(why)") }
        // Legitimate shapes must stay clean: text of strings, ternaries, labelled args, subscripts, comments.
        let good: [String] = [
            #"let s = "a / b % c [x: y] Set<Int> random""#,
            ##"let s = #"a / b \#n [k: v]"#"##,
            "let s = \"\"\"\n a / b [k: v] Set(x)\n\"\"\"",
            #"let s = "total \(a + b) and \(f(x: 1))""#,
            "let t = c ? a : b",
            "let t = [c ? a : b]",
            "let t = [f(x: 1), g(y: 2)]",
            "let t = xs[i]",
            "let t = a.b ? [1, 2] : [3]",
            "// [k: v] Set(x) a / b\nlet x = 1",
            "/* outer /* nested a / b */ still comment a % b */ let x = 1",
            "switch x {\ncase .a: break\ndefault: break\n}",
        ]
        for src in good { XCTAssertEqual(lint(src), [], "false positive: \(src)") }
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
