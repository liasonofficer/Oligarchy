import XCTest
import Foundation
@testable import MVEEngine

/// V3: save codec and validation (plan docs/plutocracy-save-and-shell-plan.md section 3 and 6 V3).
final class SaveTests: XCTestCase {

    // MARK: - helpers

    private func goldenLines(_ url: URL) throws -> [Data] {
        let data = try Data(contentsOf: url)
        var out: [Data] = []
        var start = data.startIndex
        for i in data.indices where data[i] == 0x0A {
            out.append(data.subdata(in: start..<i))
            start = i + 1
        }
        return out
    }

    private func lastStateHash(_ line: Data) -> String? {
        guard let s = String(data: line, encoding: .utf8), let r = s.range(of: "\"state_hash\":\"") else { return nil }
        let rest = s[r.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        return String(rest[rest.startIndex..<end])
    }

    /// Plays a golden file through a session; returns it with the recorded last state hash.
    private func goldenSession(_ url: URL) throws -> (GameSession, String) {
        guard let (seed, _) = GoldenParityTests.parseName(url.lastPathComponent) else {
            throw XCTSkip("bad name \(url.lastPathComponent)")
        }
        var s = GameSession(seed: seed)
        let lines = try goldenLines(url)
        for (k, lb) in lines.enumerated() {
            guard let raw = GoldenParityTests.actionField(lb), let a = Action.parse(raw) else {
                XCTFail("\(url.lastPathComponent):\(k + 1) unparseable"); break
            }
            guard case .accepted = s.apply(a) else { XCTFail("\(url.lastPathComponent):\(k + 1) rejected"); break }
        }
        return (s, lastStateHash(lines[lines.count - 1]) ?? "")
    }

    private func goldenFiles() throws -> [URL] {
        let d = TestPaths.refDir.appendingPathComponent("golden", isDirectory: true)
        return try FileManager.default.contentsOfDirectory(atPath: d.path)
            .filter { $0.hasSuffix(".jsonl") }.sorted().map { d.appendingPathComponent($0) }
    }

    private func line(_ scalars: [JSONScalar]) -> String {
        "[" + scalars.map { $0.jsonText }.joined(separator: ",") + "]\n"
    }

    /// Header fields of a valid save for `s`, to be edited per test.
    private func header(_ s: GameSession, count: Int? = nil) -> [JSONScalar] {
        [.string("plutocracy-save"), .int(1), .string("2.2"), .string(s.preset.rawValue),
         .string(s.preset.digest), .string(String(s.state.seed)), .int(count ?? s.actions.count), .string(s.hash)]
    }

    private func text(_ h: [JSONScalar], _ actions: [[JSONScalar]]) -> String {
        line(h) + actions.map { line($0) }.joined()
    }

    /// Seed 7: event choice, a borrow, end of finance.
    private func shortSession() -> GameSession {
        var s = GameSession(seed: 7)
        if case .rejected = s.apply(.chooseEvent("A")) { s.apply(.chooseEvent("B")) }
        s.apply(.borrow(10))
        s.apply(.endFinance)
        return s
    }

    private func fails(_ t: String, _ e: SaveError, file: StaticString = #filePath, line: UInt = #line) {
        switch SaveCodec.decode(t) {
        case .success: XCTFail("decoded, expected \(e)", file: file, line: line)
        case .failure(let got): XCTAssertEqual(got, e, file: file, line: line)
        }
    }

    // MARK: - (a) golden wrap and canonical round trip

    func testAllGoldenFilesWrapDecodeToLastStateHashAndReencodeByteIdentical() throws {
        let files = try goldenFiles()
        XCTAssertEqual(files.count, 600)
        for url in files {
            let (s, recorded) = try goldenSession(url)
            XCTAssertEqual(s.hash, recorded, url.lastPathComponent)
            let t1 = SaveCodec.encode(s)
            switch SaveCodec.decode(t1) {
            case .failure(let e): XCTFail("\(url.lastPathComponent): \(e)")
            case .success(let d):
                XCTAssertEqual(d.hash, recorded, url.lastPathComponent)
                XCTAssertEqual(d.actions, s.actions)
                XCTAssertEqual(d, s, url.lastPathComponent)
                XCTAssertEqual(SaveCodec.encode(d), t1, url.lastPathComponent)
            }
        }
    }

    func testCanonicalFormHeaderAndUsePowerNull() {
        var s = GameSession(seed: 14727398570297873640)
        let t0 = SaveCodec.encode(s)
        XCTAssertTrue(t0.hasPrefix("[\"plutocracy-save\",1,\"2.2\",\"default\",\"\(ConfigPreset.default.digest)\","
                                   + "\"14727398570297873640\",0,\"\(s.hash)\"]\n"))
        XCTAssertEqual(t0.split(separator: "\n").count, 1)
        s.apply(.chooseEvent("B"))
        // A 1-arg usePower line decodes and re-encodes with null; build it on a state where it is legal.
        let a = Action.parse(JSONScalar.parseList(#"["usePower",1]"#)!)
        XCTAssertEqual(a, .usePower(office: 1, target: nil))
        XCTAssertEqual(line(a!.scalars), "[\"usePower\",1,null]\n")
    }

    /// The goldens only carry the 2-arg usePower; the 1-arg form appears in cov/ rows.
    func testOneArgUsePowerFromCovIsWrittenWithNull() throws {
        var found = 0
        for f in try CoverageParityTests.files("cov") where found < 3 {
            let preset: ConfigPreset = f.tag == "v2" ? .specV2 : .default
            var s = GameSession(seed: f.seed, preset: preset)
            for l in try String(contentsOf: f.url, encoding: .utf8).split(separator: "\n") {
                guard let raw = GoldenParityTests.actionField(Data(l.utf8)), let a = Action.parse(raw) else { continue }
                guard case .accepted = s.apply(a) else { continue }
                if raw.count == 2, raw[0] == .string("usePower") {
                    let t = SaveCodec.encode(s)
                    XCTAssertTrue(t.contains(",null]\n"), f.name)
                    XCTAssertFalse(t.contains("\"usePower\",1]") || t.contains("\"usePower\",2]"), f.name)
                    let d = try SaveCodec.decode(t).get()
                    XCTAssertEqual(SaveCodec.encode(d), t)
                    found += 1
                    break
                }
            }
        }
        XCTAssertGreaterThan(found, 0, "no accepted 1-arg usePower in cov/")
    }

    func testSpecV2PresetRoundTrip() throws {
        var s = GameSession(seed: 9, preset: .specV2)
        if case .rejected = s.apply(.chooseEvent("A")) { s.apply(.chooseEvent("B")) }
        s.apply(.endFinance)
        let t = SaveCodec.encode(s)
        XCTAssertTrue(t.contains("\"specV2\""))
        let d = try SaveCodec.decode(t).get()
        XCTAssertEqual(d.preset, .specV2)
        XCTAssertEqual(d.hash, s.hash)
        XCTAssertEqual(d, s)
    }

    // MARK: - (b) P7 cut points over cov/

    func testP7CutPointsOverCov() throws {
        let files = try CoverageParityTests.files("cov")
        XCTAssertEqual(files.count, 100)
        for f in files {
            let preset: ConfigPreset = f.tag == "v2" ? .specV2 : .default
            let text = try String(contentsOf: f.url, encoding: .utf8)
            var accepted: [Action] = []
            var probe = GameSession(seed: f.seed, preset: preset)
            for l in text.split(separator: "\n") {
                guard let raw = GoldenParityTests.actionField(Data(l.utf8)), let a = Action.parse(raw) else { continue }
                if case .accepted = probe.apply(a) { accepted.append(a) }
            }
            var rng = SplitMix64(state: UInt64(f.index))
            var cuts: [Int] = []
            for _ in 0..<5 { cuts.append(Int(rng.bounded(UInt64(accepted.count + 1)))) }
            for k in cuts {
                var s = GameSession(seed: f.seed, preset: preset)
                for a in accepted[..<k] { s.apply(a) }
                switch SaveCodec.decode(SaveCodec.encode(s)) {
                case .failure(let e): XCTFail("\(f.name) cut \(k): \(e)")
                case .success(let d):
                    XCTAssertEqual(d.hash, s.hash, "\(f.name) cut \(k)")
                    XCTAssertEqual(d.state.phase, s.state.phase, "\(f.name) cut \(k)")
                    XCTAssertEqual(d.actions.count, k)
                    XCTAssertEqual(d, s, "\(f.name) cut \(k)")
                }
            }
        }
    }

    // MARK: - (c) one test per SaveError case

    func testEmpty() { fails("", .empty) }

    func testTooLarge() {
        XCTAssertEqual(SaveCodec.decode(utf8: [UInt8](repeating: 0x61, count: 65_537)), .failure(.tooLarge))
        // Exactly 64 KiB passes the size check (and fails later, on structure).
        XCTAssertEqual(SaveCodec.decode(utf8: [UInt8](repeating: 0x61, count: 65_536)),
                       .failure(.badLineFormat(line: 1)))
    }

    func testCRLF() {
        let s = shortSession()
        let t = SaveCodec.encode(s).replacingOccurrences(of: "\n", with: "\r\n")
        fails(t, .badLineFormat(line: 1))
        var lines = SaveCodec.encode(s).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        lines[1] += "\r"
        fails(lines.joined(separator: "\n"), .badLineFormat(line: 2))
    }

    func testMissingFinalNewline() {
        let s = shortSession()
        var t = SaveCodec.encode(s)
        t.removeLast()
        fails(t, .badLineFormat(line: s.actions.count + 1))
    }

    func testBlankLine() {
        let s = shortSession()
        let l = SaveCodec.encode(s).split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        fails(([l[0], ""] + l[1...]).joined(separator: "\n"), .badLineFormat(line: 2))
        fails(SaveCodec.encode(s) + "\n", .badLineFormat(line: s.actions.count + 2))
        fails("\n", .badLineFormat(line: 1))
    }

    func testBOM() {
        fails("\u{FEFF}" + SaveCodec.encode(shortSession()), .badLineFormat(line: 1))
    }

    func testInvalidUTF8() {
        var b = Array(SaveCodec.encode(shortSession()).utf8)
        b[b.count - 3] = 0xFF
        XCTAssertEqual(SaveCodec.decode(utf8: b), .failure(.badLineFormat(line: shortSession().actions.count + 1)))
    }

    func testBadHeader() {
        let s = shortSession()
        let acts = s.actions.map { $0.scalars }
        fails("not json\n", .badHeader)
        fails(text(Array(header(s).dropLast()), acts), .badHeader)
        var h = header(s)
        h[6] = .string("3")
        fails(text(h, acts), .badHeader)
        h = header(s)
        h[1] = .string("1")
        fails(text(h, acts), .badHeader)
        fails("[\"plutocracy-save\",1,\"2.2\",\"default\",\"a\",\"1\",0,\"h\",9]\n", .badHeader)
        fails("[\"plutocracy-save\",1.0,\"2.2\",\"default\",\"a\",\"1\",0,\"h\"]\n", .badHeader)
    }

    func testWrongMagic() {
        let s = shortSession()
        var h = header(s)
        h[0] = .string("plutocracy-sav")
        fails(text(h, s.actions.map { $0.scalars }), .wrongMagic)
    }

    func testUnsupportedFormat() {
        let s = shortSession()
        var h = header(s)
        h[1] = .int(2)
        fails(text(h, s.actions.map { $0.scalars }), .unsupportedFormat(2))
    }

    func testRulesMismatch() {
        let s = shortSession()
        var h = header(s)
        h[2] = .string("2.1")
        fails(text(h, s.actions.map { $0.scalars }), .rulesMismatch("2.1"))
    }

    func testUnknownPreset() {
        let s = shortSession()
        var h = header(s)
        h[3] = .string("x")
        fails(text(h, s.actions.map { $0.scalars }), .unknownPreset("x"))
    }

    func testConfigMismatch() {
        let s = shortSession()
        var h = header(s)
        guard case .string(let d) = h[4] else { return XCTFail() }
        let flipped = (d.first == "0" ? "1" : "0") + d.dropFirst()
        h[4] = .string(flipped)
        fails(text(h, s.actions.map { $0.scalars }), .configMismatch)
        // The digest of the other preset is also a mismatch.
        h[4] = .string(ConfigPreset.specV2.digest)
        fails(text(h, s.actions.map { $0.scalars }), .configMismatch)
    }

    func testBadSeed() {
        let s = shortSession()
        let acts = s.actions.map { $0.scalars }
        for bad in ["+5", "05", "18446744073709551616", "", "-1", "5 ", "0x5", "٥", "000"] {
            var h = header(s)
            h[5] = .string(bad)
            fails(text(h, acts), .badSeed)
        }
        // Boundary values that are valid: "0" and the UInt64 maximum decode (and fail later on the hash).
        for ok in ["0", "18446744073709551615"] {
            var h = header(s)
            h[5] = .string(ok)
            fails(text(h, acts), .hashMismatch)
        }
    }

    func testCountMismatch() {
        let s = shortSession()
        let acts = s.actions.map { $0.scalars }
        fails(text(header(s, count: s.actions.count + 1), acts), .countMismatch)
        fails(text(header(s, count: s.actions.count - 1), acts), .countMismatch)
        fails(text(header(s, count: -1), acts), .countMismatch)
    }

    func testTooManyActions() {
        let s = GameSession(seed: 7)
        let acts = [[JSONScalar]](repeating: [.string("advance")], count: 253)
        fails(text(header(s, count: 253), acts), .tooManyActions)
        // 252 consistent lines pass this check (and then fail in replay, not here).
        let ok = [[JSONScalar]](repeating: [.string("advance")], count: 252)
        fails(text(header(s, count: 252), ok), .rejectedAction(line: 2, .wrongPhase))
    }

    func testMalformedAction() {
        let s = GameSession(seed: 7)
        fails(text(header(s, count: 1), []).replacingOccurrences(of: "\n", with: "\n") + "[\"borrow\",1000.0]\n",
              .malformedAction(line: 2))
        fails(line(header(s, count: 1)) + "[\"nope\"]\n", .malformedAction(line: 2))
        fails(line(header(s, count: 1)) + "[\"borrow\"]\n", .malformedAction(line: 2))
        fails(line(header(s, count: 1)) + "{\"a\":1}\n", .malformedAction(line: 2))
        fails(line(header(s, count: 2)) + "[\"endFinance\"]\n[\"borrow\",1e2]\n", .rejectedAction(line: 2, .wrongPhase))
    }

    func testRejectedActionBorrowOverCreditRoom() throws {
        var s = GameSession(seed: 7)
        if case .rejected = s.apply(.chooseEvent("A")) { s.apply(.chooseEvent("B")) }
        let room = try XCTUnwrap(s.legal.finance?.borrow.range?.upperBound)
        let over = Action.borrow(room + 1)
        guard case .rejected(let reason) = s.applying(over).1 else { return XCTFail("probe accepted") }
        XCTAssertEqual(reason, .borrowOutOfRange)
        let acts = s.actions.map { $0.scalars } + [over.scalars]
        fails(text(header(s, count: acts.count), acts), .rejectedAction(line: acts.count + 1, .borrowOutOfRange))
    }

    func testActionAfterRunOver() throws {
        var chosen: GameSession?
        for url in try goldenFiles() {
            let (s, _) = try goldenSession(url)
            if s.state.phase == .runOver && s.actions.count < GameSession.maxActions { chosen = s; break }
        }
        let s = try XCTUnwrap(chosen)
        let acts = s.actions.map { $0.scalars } + [[JSONScalar.string("advance")]]
        let t = text(header(s, count: acts.count), acts)
        fails(t, .rejectedAction(line: acts.count + 1, .wrongPhase))
        // Without the extra action the same file is valid.
        XCTAssertNoThrow(try SaveCodec.decode(SaveCodec.encode(s)).get())
    }

    func testFlippedFinalHash() {
        let s = shortSession()
        var h = header(s)
        guard case .string(let fh) = h[7] else { return XCTFail() }
        h[7] = .string(String(fh.dropLast()) + (fh.last == "0" ? "1" : "0"))
        fails(text(h, s.actions.map { $0.scalars }), .hashMismatch)
    }

    func testFirstFailureWins() {
        let s = shortSession()
        var h = header(s, count: 99)
        h[0] = .string("bad")
        h[1] = .int(2)
        fails(text(h, s.actions.map { $0.scalars }), .wrongMagic)
        h[0] = .string("plutocracy-save")
        fails(text(h, s.actions.map { $0.scalars }), .unsupportedFormat(2))
    }

    // MARK: - (d) source-level guarantees

    func testSaveSourceNamesNoDeckOrRngToken() throws {
        let url = TestPaths.sources.appendingPathComponent("MVEEngine/Save.swift")
        let src = try String(contentsOf: url, encoding: .utf8).lowercased()
        XCTAssertFalse(src.contains("rngstate"))
        XCTAssertFalse(src.contains("deck"))
        XCTAssertFalse(src.contains("import foundation"))
        XCTAssertEqual(LintTests.lintSource(name: "Save.swift", text: try String(contentsOf: url, encoding: .utf8)), [])
    }

    func testSaveTextStoresOnlyHeaderFieldsAndActions() {
        let t = SaveCodec.encode(shortSession())
        let lines = t.split(separator: "\n")
        XCTAssertEqual(JSONScalar.parseList(String(lines[0]))?.count, 8)
        XCTAssertFalse(t.contains("rng"))
        XCTAssertFalse(t.lowercased().contains("deck"))
    }
}
