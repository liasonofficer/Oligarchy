import XCTest
import Foundation
@testable import MVEEngine

/// S8: golden parity (P8) and Monte Carlo cross-check (plan SD1, SD9, SD10, SD11).
///
/// Goldens are read in place (tools/mve_ref/golden = DEFAULT, golden_spec_v2 = SPEC_V2). For every line k of
/// every file Swift applies the recorded action (parsed as [JSONScalar]) to the state after line k-1 (line 0 =
/// newGame(seed from the file name)), asserts no `.rejected`, rebuilds the whole row (action echo from the
/// scalars, Swift stateHash, Swift key fields) with the canonical key order and requires byte equality with the
/// golden line. At EOF: phase must be runOver, exactly one trailing "\n", nothing after runOver.
final class GoldenParityTests: XCTestCase {

    /// Lock-protected result slots for concurrentPerform.
    final class Box<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var storage: [T]
        init(_ a: [T]) { storage = a }
        func set(_ i: Int, _ v: T) { lock.lock(); storage[i] = v; lock.unlock() }
        var items: [T] { lock.lock(); defer { lock.unlock() }; return storage }
    }

    // MARK: - Sets

    struct GoldenSet {
        let name: String      // directory name and golden_stats.json key
        let config: Config
    }

    static let defaultSet = GoldenSet(name: "golden", config: .default)
    static let specV2Set = GoldenSet(name: "golden_spec_v2", config: .specV2)
    static let bots = ["conservative", "political", "aggressive"]  // bots.MAIN_BOTS, frozen trio

    /// "seed001_political.jsonl" -> (1, "political"). The seed is parsed as UInt64.
    static func parseName(_ file: String) -> (seed: UInt64, bot: String)? {
        guard file.hasSuffix(".jsonl"), file.hasPrefix("seed") else { return nil }
        let core = file.dropLast(".jsonl".count).dropFirst("seed".count)
        let parts = core.split(separator: "_", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, let seed = UInt64(parts[0]) else { return nil }
        return (seed, String(parts[1]))
    }

    static func expectedNames() -> [String] {
        var out: [String] = []
        for bot in bots {
            for seed in 1...200 { out.append("seed" + pad3(seed) + "_" + bot + ".jsonl") }
        }
        return out.sorted()
    }

    private static func pad3(_ n: Int) -> String {
        let s = String(n)
        return String(repeating: "0", count: max(0, 3 - s.count)) + s
    }

    static func files(of set: GoldenSet) throws -> [URL] {
        let dir = TestPaths.refDir.appendingPathComponent(set.name, isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path)
            .filter { $0.hasSuffix(".jsonl") }.sorted()
        return names.map { dir.appendingPathComponent($0) }
    }

    // MARK: - Row parsing and building

    /// Only the action is decoded; every other field is compared as bytes (rng_state/seed never become numbers).
    /// The action text sits between `"action":` and `,"cash":` in the canonical row and goes through the
    /// strict scalar parser (not JSONDecoder, which would accept `1.0` as an int). nil if absent/unparseable.
    static func actionField(_ line: Data) -> [JSONScalar]? {
        let bytes = Array(line)
        let open = Array(#""action":"#.utf8)
        let close = Array(#","cash":"#.utf8)
        func find(_ pat: [UInt8], from: Int) -> Int? {
            if bytes.count < pat.count || from > bytes.count - pat.count { return nil }
            for i in from...(bytes.count - pat.count) where Array(bytes[i..<(i + pat.count)]) == pat { return i }
            return nil
        }
        guard let o = find(open, from: 0), let c = find(close, from: o + open.count) else { return nil }
        return JSONScalar.parseList(utf8: Array(bytes[(o + open.count)..<c]))
    }

    static func actionText(_ a: [JSONScalar]) -> String {
        "[" + a.map { $0.jsonText }.joined(separator: ",") + "]"
    }

    private static func intsText(_ a: [Int]) -> String { "[" + a.map { String($0) }.joined(separator: ",") + "]" }

    /// Canonical (sorted-key, compact) golden row: V, action, cash, debt, heat, influence, offices, phase, q,
    /// rng_state, seats, shares, state_hash.
    static func buildRow(_ s: GameState, action: [JSONScalar]) -> String {
        let offs = s.offices.map { "[\($0.held),\($0.loyalty),\($0.retainerOn),\($0.tenure)]" }.joined(separator: ",")
        var r = "{\"V\":" + intsText(s.firms.map { $0.v })
        r += ",\"action\":" + actionText(action)
        r += ",\"cash\":\(s.cash),\"debt\":\(s.debt),\"heat\":\(s.heat),\"influence\":\(s.influence)"
        r += ",\"offices\":[" + offs + "]"
        r += ",\"phase\":\"" + s.phase.rawValue + "\",\"q\":\(s.q),\"rng_state\":\(s.rngState)"
        r += ",\"seats\":" + intsText(s.firms.map { $0.seats })
        r += ",\"shares\":" + intsText(s.firms.map { $0.share })
        r += ",\"state_hash\":\"" + stateHash(s) + "\"}"
        return r
    }

    struct Counters {
        var files = 0
        var lines = 0
        var setRetainerBool = 0
        var borrowInt = 0
    }

    struct FileResult {
        var failure: String?
        var lines = 0
        var setRetainerBool = 0
        var borrowInt = 0
    }

    /// Replay one golden file; returns the first failure message, if any.
    static func checkFile(_ url: URL, config: Config) -> FileResult {
        var res = FileResult()
        let file = url.lastPathComponent
        guard let (seed, bot) = parseName(file), bots.contains(bot) else {
            res.failure = "\(file): unparseable file name"
            return res
        }
        guard let data = try? Data(contentsOf: url) else { res.failure = "\(file): unreadable"; return res }
        // Whole-file byte checks: non-empty, ends with exactly one "\n".
        guard data.last == 0x0A, data.count >= 2, data[data.count - 2] != 0x0A else {
            res.failure = "\(file): file must end with exactly one \\n and have no empty lines at the end"
            return res
        }
        var lineBytes: [Data] = []
        var start = data.startIndex
        for i in data.indices where data[i] == 0x0A {
            lineBytes.append(data.subdata(in: start..<i))
            start = i + 1
        }
        var state = newGame(seed: seed, config: config)
        for (k0, lb) in lineBytes.enumerated() {
            let k = k0 + 1
            guard !lb.isEmpty, let golden = String(data: lb, encoding: .utf8) else {
                res.failure = "\(file):\(k): empty or non-UTF-8 line"
                return res
            }
            if state.phase == .runOver {
                res.failure = "\(file):\(k): line after runOver"
                return res
            }
            guard let a = actionField(lb) else {
                res.failure = "\(file):\(k): undecodable row: \(golden)"
                return res
            }
            if case .string(let name)? = a.first {
                if name == "setRetainer", a.count == 3, case .bool = a[2] { res.setRetainerBool += 1 }
                if name == "borrow", a.count == 2, case .int = a[1] { res.borrowInt += 1 }
            }
            let (next, events) = reduce(state, raw: a)
            if let rej = events.first(where: { if case .rejected = $0 { return true } else { return false } }) {
                res.failure = "\(file):\(k): action \(actionText(a)) rejected: \(rej.tag)"
                return res
            }
            state = next
            let mine = buildRow(state, action: a)
            if Array(mine.utf8) != Array(lb) {
                res.failure = "\(file):\(k): action \(actionText(a)) MISMATCH\n  golden: \(golden)\n  swift:  \(mine)\n"
                    + "  swift canonical state: \(canonicalJSON(state))"
                return res
            }
            res.lines += 1
        }
        if state.phase != .runOver {
            res.failure = "\(file): file does not end in runOver (phase \(state.phase.rawValue))"
        }
        return res
    }

    /// Runs the whole set (concurrently over files) and returns counters; fails with the first bad file
    /// in sorted order.
    private func runSet(_ set: GoldenSet) throws -> Counters {
        let t0 = Date()
        let urls = try Self.files(of: set)
        XCTAssertEqual(urls.map { $0.lastPathComponent }, Self.expectedNames(),
                       "\(set.name): expected exactly seeds 1...200 x \(Self.bots)")
        let box = Box([FileResult](repeating: FileResult(), count: urls.count))
        DispatchQueue.concurrentPerform(iterations: urls.count) { i in
            let r = Self.checkFile(urls[i], config: set.config)
            box.set(i, r)
        }
        let results = box.items
        var c = Counters()
        c.files = urls.count
        for r in results {
            c.lines += r.lines
            c.setRetainerBool += r.setRetainerBool
            c.borrowInt += r.borrowInt
        }
        if let bad = results.first(where: { $0.failure != nil }) {
            XCTFail("P8 \(set.name): " + (bad.failure ?? ""))
        }
        // R3: JSON booleans and integers must keep their kind.
        XCTAssertGreaterThan(c.setRetainerBool, 0, "\(set.name): no setRetainer line decoded as Bool")
        XCTAssertGreaterThan(c.borrowInt, 0, "\(set.name): no borrow line decoded as Int")
        let dt = Date().timeIntervalSince(t0)
        print("P8 \(set.name): \(c.files) files, \(c.lines) lines/actions compared byte for byte, "
              + "setRetainer(bool)=\(c.setRetainerBool) borrow(int)=\(c.borrowInt), \(dt) s")
        return c
    }

    func testP8_goldenDefaultReplaysByteForByte() throws {
        let c = try runSet(Self.defaultSet)
        XCTAssertEqual(c.files, 600)
    }

    func testP8_goldenSpecV2ReplaysByteForByte() throws {
        let c = try runSet(Self.specV2Set)
        XCTAssertEqual(c.files, 600)
    }

    /// The echo must round-trip null and 2-element forms and keep large unsigned numbers out of the numeric path.
    func testP8_rowBuilderUnitChecks() throws {
        XCTAssertEqual(Self.actionText([.string("usePower"), .int(1), .null]), "[\"usePower\",1,null]")
        XCTAssertEqual(Self.actionText([.string("setRetainer"), .int(0), .bool(true)]), "[\"setRetainer\",0,true]")
        XCTAssertEqual(Self.actionText([.string("usePower"), .int(0), .int(2)]), "[\"usePower\",0,2]")
        XCTAssertEqual(Self.actionText([.string("endFinance")]), "[\"endFinance\"]")
        let d = JSONDecoder()
        let a = try d.decode([JSONScalar].self, from: Data("[\"setRetainer\",0,true]".utf8))
        XCTAssertEqual(a, [.string("setRetainer"), .int(0), .bool(true)])
        let b = try d.decode([JSONScalar].self, from: Data("[\"borrow\",1]".utf8))
        XCTAssertEqual(b, [.string("borrow"), .int(1)])
        XCTAssertEqual(Self.parseName("seed001_political.jsonl")?.seed, 1)
        XCTAssertEqual(Self.parseName("seed200_aggressive.jsonl")?.bot, "aggressive")
        XCTAssertNil(Self.parseName("seedXYZ_political.jsonl"))
    }

    // MARK: - Monte Carlo cross-check

    struct Run { var score: Int; var indicted: Bool; var bankrupt: Bool; var divest: Bool; var margin: Bool }

    /// Replays the recorded actions of one file (no byte checks) and extracts the run record.
    static func runRecord(_ url: URL, config: Config) -> Run? {
        guard let (seed, _) = parseName(url.lastPathComponent),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var actions: [[JSONScalar]] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let a = actionField(Data(line.utf8)) else { return nil }
            actions.append(a)
        }
        let (s, events) = replay(seed: seed, rawActions: actions, config: config)
        var div = false, mar = false
        for e in events {
            switch e {
            case .divestiture: div = true
            case .settle(.marginCallSold): mar = true
            default: break
            }
        }
        return Run(score: s.score, indicted: s.indicted != 0, bankrupt: s.bankrupt != 0,
                   divest: div, margin: mar)
    }

    static func nearestRank(_ s: [Int], _ pct: Int) -> Int {
        let n = s.count
        let k = tdiv(pct * n + 99, 100)  // ceil(pct * n / 100), non-negative operands
        return s[max(1, k) - 1]
    }

    static func stats(_ runs: [Run]) -> [String: Int] {
        let s = runs.map { $0.score }.sorted()
        let n = s.count
        let k = tdiv(n + 9, 10)  // ceil(n / 10)
        let ind = runs.filter { $0.indicted }.count
        let bank = runs.filter { $0.bankrupt && !$0.indicted }.count
        return ["n": n, "mean": tdiv(s.reduce(0, +), n), "median": s[tdiv(n - 1, 2)],
                "p10": nearestRank(s, 10), "p90": nearestRank(s, 90), "max": s[n - 1],
                "bottom_decile_mean": tdiv(s[0..<k].reduce(0, +), k),
                "surv_n": n - ind - bank, "indicted_n": ind, "bankrupt_n": bank]
    }

    /// Run-level divest/margin-call counts (not in golden_stats.json): from one run of the Python reference
    /// (tools/mve_ref bots.run_game, event names "divestiture" / "marginCallSold" per run), seeds 1-200.
    /// [divest_n, margin_n] per set/bot.
    static let expectedDivestMargin: [String: [Int]] = [
        "golden/conservative": [0, 0], "golden/political": [0, 0], "golden/aggressive": [125, 123],
        "golden_spec_v2/conservative": [0, 0], "golden_spec_v2/political": [0, 0],
        "golden_spec_v2/aggressive": [158, 72],
    ]

    private func monteCarlo(_ set: GoldenSet) throws {
        guard let root = try TestPaths.jsonFixture("golden_stats.json") as? [String: Any],
              let perBot = root[set.name] as? [String: Any] else {
            return XCTFail("golden_stats.json: missing \(set.name)")
        }
        let dir = TestPaths.refDir.appendingPathComponent(set.name, isDirectory: true)
        for bot in Self.bots {
            guard let expected = perBot[bot] as? [String: Any] else { return XCTFail("missing bot \(bot)") }
            let urls = (1...200).map { dir.appendingPathComponent("seed" + Self.pad3($0) + "_" + bot + ".jsonl") }
            let rbox = Box([Run?](repeating: nil, count: urls.count))
            DispatchQueue.concurrentPerform(iterations: urls.count) { i in
                rbox.set(i, Self.runRecord(urls[i], config: set.config))
            }
            let runs = rbox.items
            XCTAssertFalse(runs.contains { $0 == nil }, "\(set.name)/\(bot): unreadable run")
            let rs = runs.compactMap { $0 }
            let got = Self.stats(rs)
            XCTAssertEqual(Set(expected.keys), Set(got.keys), "\(set.name)/\(bot): stat key set")
            for key in got.keys.sorted() {
                XCTAssertEqual(got[key], expected[key] as? Int, "\(set.name)/\(bot).\(key)")
            }
            let div = rs.filter { $0.divest }.count
            let mar = rs.filter { $0.margin }.count
            XCTAssertEqual([div, mar], Self.expectedDivestMargin[set.name + "/" + bot],
                           "\(set.name)/\(bot): [divest_n, margin_n]")
            print("MonteCarlo \(set.name)/\(bot): \(got) divest_n=\(div) margin_n=\(mar)")
        }
    }

    func testMonteCarlo_goldenDefault() throws { try monteCarlo(Self.defaultSet) }
    func testMonteCarlo_goldenSpecV2() throws { try monteCarlo(Self.specV2Set) }
}
