import XCTest
import Foundation
@testable import MVEEngine

/// S9: random-play parity (cov/ = 100 plain games, covx/ = steered targeted games), coverage assertions,
/// invariants after every action, prefix-replay (P7) and the Swift random player twin.
///
/// Row format (Python make_fixtures.cov_game): golden row + "rejected": reason or "". Every attempted action
/// (accepted or rejected) is replayed; the rebuilt row must equal the fixture line byte for byte.
final class CoverageParityTests: XCTestCase {

    struct CovFile {
        let url: URL
        let name: String
        let tag: String        // "default" | "v2"
        let index: Int
        let seed: UInt64
        var config: Config { tag == "v2" ? .specV2 : .default }
    }

    static func files(_ dirName: String) throws -> [CovFile] {
        let dir = TestPaths.fixtures.appendingPathComponent(dirName, isDirectory: true)
        let names = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".jsonl") }.sorted()
        return names.map { n in
            let parts = n.dropLast(6).split(separator: "_")
            return CovFile(url: dir.appendingPathComponent(n), name: dirName + "/" + n, tag: String(parts[0]),
                           index: Int(parts[1])!, seed: UInt64(parts[2])!)
        }
    }

    struct Tally: Sendable {
        var counts: [String: Int] = [:]
        var viol = Violations()
        var stats = GameStats()
        var failure: String? = nil
        var rows = 0
        var maxSteps = 0
        var notRunOver = 0
        mutating func bump(_ k: String, _ tag: String) { counts[k, default: 0] += 1; counts[tag + ":" + k, default: 0] += 1 }
        mutating func merge(_ o: Tally) {
            for (k, n) in o.counts { counts[k, default: 0] += n }
            viol.merge(o.viol); stats.add(o.stats)
            if failure == nil { failure = o.failure }
            rows += o.rows; maxSteps = max(maxSteps, o.maxSteps); notRunOver += o.notRunOver
        }
    }

    private struct RowIn: Decodable { let action: [JSONScalar] }

    /// Replays one file: byte-compares every row, tallies coverage, applies the invariants after every action,
    /// and checks prefix replay (P7).
    static func replayFile(_ f: CovFile) -> Tally {
        var t = Tally()
        var v = Violations()
        v.tag = f.name
        guard let text = try? String(contentsOf: f.url, encoding: .utf8) else { t.failure = "\(f.name): unreadable"; return t }
        if !text.hasSuffix("\n") || text.hasSuffix("\n\n") { t.failure = "\(f.name): must end with exactly one newline" }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false).dropLast()
        var s = newGame(seed: f.seed, config: f.config)
        var h = stateHash(s)
        var perQ: [Int: Int] = [:]
        var actions: [[JSONScalar]] = []
        var hashes: [String] = []
        for (k, line) in lines.enumerated() {
            guard let row = try? JSONDecoder().decode(RowIn.self, from: Data(line.utf8)) else {
                t.failure = t.failure ?? "\(f.name) line \(k + 1): undecodable"; return t
            }
            let (ns, evs) = reduce(s, raw: row.action)
            let nh = stateHash(ns)
            var reasonText = ""
            for e in evs { if case .rejected(let r) = e { reasonText = r.rawValue } }
            var built = GoldenParityTests.buildRow(ns, action: row.action)
            let marker = ",\"rng_state\":"
            if let r = built.range(of: marker) { built.replaceSubrange(r, with: ",\"rejected\":\"\(reasonText)\"" + marker) }
            if built != String(line) && t.failure == nil {
                t.failure = "\(f.name) line \(k + 1) action \(row.action.map { $0.jsonText })\n  want \(line)\n  got  \(built)"
            }
            Invariants.checkStep(prev: s, prevHash: h, raw: row.action, next: ns, nextHash: nh, events: evs,
                                 perQ: &perQ, stats: &t.stats, v: &v)
            tally(&t, tag: f.tag, raw: row.action, events: evs, rejectedReason: reasonText, prev: s, next: ns)
            actions.append(row.action)
            hashes.append(nh)
            s = ns
            h = nh
            t.rows += 1
        }
        t.maxSteps = actions.count
        if s.phase != .runOver { t.notRunOver += 1 }
        Invariants.checkEnd(s, gameSeed: f.seed, perQ: perQ, stats: &t.stats, v: &v)
        // End state class
        if s.indicted != 0 { t.bump("end:indicted", f.tag) }
        else if s.bankrupt != 0 { t.bump("end:bankrupt", f.tag) }
        else if s.phase == .runOver { t.bump("end:surviving", f.tag) }
        // P7: replay a prefix, then the rest; both hashes must match the recorded ones.
        let k = actions.isEmpty ? 0 : (f.index * 7 + 3) % actions.count
        var r = newGame(seed: f.seed, config: f.config)
        for a in actions[..<k] { r = reduce(r, raw: a).0 }
        if k > 0 && stateHash(r) != hashes[k - 1] { v.bad("P7", "prefix hash differs at k=\(k)") }
        for a in actions[k...] { r = reduce(r, raw: a).0 }
        if stateHash(r) != h { v.bad("P7", "prefix + rest hash differs from full replay") }
        if replay(seed: f.seed, rawActions: actions, config: f.config).0 != s { v.bad("P7", "replay() state differs") }
        t.viol = v
        return t
    }

    private static func tally(_ t: inout Tally, tag: String, raw: [JSONScalar], events: [Event],
                              rejectedReason: String, prev: GameState, next: GameState) {
        if !rejectedReason.isEmpty {
            t.bump("rej:" + rejectedReason, tag)
            return
        }
        let name = Invariants.verb(raw)
        t.bump("verb:" + name, tag)
        switch name {
        case "setStance":
            let st = Invariants.intArg(raw, 2) ?? -1
            t.bump("stance:" + (st == 0 ? "standard" : st == 1 ? "predatory" : "gouge"), tag)
        case "usePower": t.bump("usePower:\(Invariants.intArg(raw, 1) ?? -1)", tag)
        case "captureOffice": t.bump("capture:\(Invariants.intArg(raw, 1) ?? -1)", tag)
        case "reinforce": t.bump("reinforce:\(Invariants.intArg(raw, 1) ?? -1)", tag)
        default: break
        }
        for e in events {
            switch e {
            case .divestiture: t.bump("ev:divestiture", tag)
            case .settle(.marginCallSold): t.bump("ev:marginCallSold", tag)
            case .settle(.bankruptcy): t.bump("ev:bankruptcy", tag)
            case .runLost(let why): t.bump("ev:runLost:" + why, tag)
            case .quashProbe: t.bump("ev:quash", tag)
            case .emergencySubsidy: t.bump("ev:subsidy", tag)
            case .targetedAudit: t.bump("ev:targetedAudit", tag)
            case .officeLost: t.bump("ev:officeLost", tag)
            case .counterLobby: t.bump("ev:counterLobby", tag)
            case .dojRoll(_, _, let hit): t.bump(hit ? "ev:dojHit" : "ev:dojMiss", tag)
            case .controlGained: t.bump("ev:controlGained", tag)
            default: break
            }
        }
        if next.firms.contains(where: { $0.seats == 3 }) { t.bump("state:seat3", tag) }
    }

    nonisolated(unsafe) static var cache: [String: (Tally, Double)] = [:]
    static let lock = NSLock()

    /// Replays a directory once per process (concurrently over files).
    static func run(_ dirName: String) throws -> (Tally, Double) {
        lock.lock()
        defer { lock.unlock() }
        if let c = cache[dirName] { return c }
        let t0 = Date()
        let fs = try files(dirName)
        let box = GoldenParityTests.Box([Tally](repeating: Tally(), count: fs.count))
        DispatchQueue.concurrentPerform(iterations: fs.count) { i in box.set(i, replayFile(fs[i])) }
        var total = Tally()
        for r in box.items { total.merge(r) }
        let out = (total, Date().timeIntervalSince(t0))
        cache[dirName] = out
        return out
    }

    // MARK: - Parity

    private func parity(_ dir: String, expectFiles: Int) throws {
        let (t, dt) = try Self.run(dir)
        XCTAssertEqual(try Self.files(dir).count, expectFiles)
        if let f = t.failure { XCTFail("Coverage parity \(dir): \(f)") }
        XCTAssertEqual(t.notRunOver, 0, "\(dir): games that did not end in runOver (step cap hit)")
        XCTAssertLessThan(t.maxSteps, PropertyTests.stepCap)
        let rej = t.counts.filter { $0.key.hasPrefix("rej:") }.reduce(0) { $0 + $1.value }
        XCTAssertGreaterThan(rej, 100)
        print("Coverage \(dir): \(expectFiles) files, \(t.rows) rows byte-identical, rejected rows \(rej), "
              + "max steps/game \(t.maxSteps), games not ending in runOver \(t.notRunOver), \(dt) s")
    }

    func testCoverage_covRowsReplayByteForByte() throws { try parity("cov", expectFiles: 100) }
    func testCoverage_covxRowsReplayByteForByte() throws { try parity("covx", expectFiles: 600) }

    // MARK: - Invariants and P7 on every cov / covx game

    func testCoverage_invariantsAndP7OnEveryReplay() throws {
        for dir in ["cov", "covx"] {
            let (t, _) = try Self.run(dir)
            XCTAssertEqual(t.viol.total, 0, "\(dir): \(t.viol.byProp.mapValues { Array($0.prefix(3)) })")
        }
    }

    // MARK: - Coverage assertions (accepted instances over cov + covx, and per preset where reachable)

    /// (key, minimum over both sets, minimum per preset)
    static let required: [(String, Int, Int)] = [
        ("verb:chooseEvent", 1, 1), ("verb:setStance", 1, 1), ("verb:setRetainer", 1, 1), ("verb:borrow", 1, 1),
        ("verb:repay", 1, 1), ("verb:endFinance", 1, 1), ("verb:lobby", 1, 1), ("verb:buySeat", 1, 1),
        ("verb:captureOffice", 1, 1), ("verb:reinforce", 1, 1), ("verb:usePower", 1, 1), ("verb:prSpin", 1, 1),
        ("verb:endActions", 1, 1), ("verb:advance", 1, 1),
        ("stance:predatory", 1, 1), ("stance:gouge", 1, 1),
        ("usePower:0", 1, 1), ("usePower:1", 1, 1), ("usePower:2", 1, 1),
        ("capture:0", 1, 1), ("capture:1", 1, 1), ("capture:2", 1, 1),
        ("ev:quash", 1, 1), ("ev:subsidy", 1, 1), ("ev:targetedAudit", 1, 1),
        ("ev:divestiture", 1, 1), ("ev:marginCallSold", 1, 1), ("ev:bankruptcy", 1, 1),
        ("ev:runLost:indicted", 1, 1), ("ev:dojHit", 1, 1), ("ev:dojMiss", 1, 1),
        ("ev:officeLost", 1, 1), ("ev:counterLobby", 1, 1), ("state:seat3", 1, 1),
        ("end:indicted", 1, 1), ("end:bankrupt", 1, 1), ("end:surviving", 1, 1),
    ]

    /// Rejection reasons that random play can produce (the player only emits well-formed, in-range actions).
    static let requiredReasons = ["choiceNotOffered", "borrowOutOfRange", "repayOutOfRange", "insufficientCash",
                                  "insufficientInfluence", "lobbyTooSmall", "noActionPoints", "financeCapReached",
                                  "officeAlreadyHeld", "officeNotHeld", "recaptureBlocked", "powerUsedThisQuarter",
                                  "targetControlled", "allSeatsHeld", "divestLock"]

    func testCoverage_requiredBehavioursAppearAcrossCovSets() throws {
        var all = Tally()
        all.merge(try Self.run("cov").0)
        all.merge(try Self.run("covx").0)
        var table: [String] = []
        for (key, minAll, minPer) in Self.required {
            let n = all.counts[key] ?? 0
            let d = all.counts["default:" + key] ?? 0
            let v = all.counts["v2:" + key] ?? 0
            table.append("\(key) total=\(n) default=\(d) v2=\(v)")
            XCTAssertGreaterThanOrEqual(n, minAll, "coverage: \(key) total")
            XCTAssertGreaterThanOrEqual(d, minPer, "coverage: \(key) on DEFAULT")
            XCTAssertGreaterThanOrEqual(v, minPer, "coverage: \(key) on SPEC_V2")
        }
        for r in Self.requiredReasons {
            let n = all.counts["rej:" + r] ?? 0
            table.append("rej:\(r) total=\(n) default=\(all.counts["default:rej:" + r] ?? 0) v2=\(all.counts["v2:rej:" + r] ?? 0)")
            XCTAssertGreaterThanOrEqual(n, 1, "coverage: rejection reason \(r)")
        }
        // The calibration flag is a Config switch no preset sets; it is covered by the engine vectors.
        XCTAssertFalse(Config.default.calibration)
        XCTAssertFalse(Config.specV2.calibration)
        print("Coverage table (cov + covx):\n" + table.joined(separator: "\n"))
    }

    /// cov/ alone is already complete except the verbs plain random play rarely reaches; this pins what covx adds.
    func testCoverage_covxAddsTheMissingOfficeVerbs() throws {
        let cov = try Self.run("cov").0
        let covx = try Self.run("covx").0
        XCTAssertEqual(cov.counts["usePower:2"] ?? 0, 0, "if cov/ now reaches Subsidy, covx is redundant for it")
        XCTAssertGreaterThan(covx.counts["usePower:2"] ?? 0, 0)
        XCTAssertGreaterThan(covx.counts["usePower:1"] ?? 0, 0)
        XCTAssertGreaterThan(covx.counts["capture:2"] ?? 0, 0)
    }

    // MARK: - Swift random player twin

    /// The Swift RandomPlayer chooses exactly the actions the Python player recorded in cov/ (same seeds).
    func testCoverage_swiftRandomPlayerReproducesPythonCovActions() throws {
        let prs = PropertyTests.pairs(50)
        for f in try Self.files("cov") {
            let (g, p) = prs[f.index]
            XCTAssertEqual(g, f.seed, f.name)
            var s = newGame(seed: g, config: f.config)
            var player = RandomPlayer(seed: p)
            let text = try String(contentsOf: f.url, encoding: .utf8)
            for (k, line) in text.split(separator: "\n").enumerated() {
                let want = try JSONDecoder().decode(RowIn.self, from: Data(line.utf8)).action
                let got = player.choose(s)
                if got != want {
                    XCTFail("\(f.name) line \(k + 1): swift player chose \(got.map { $0.jsonText }), python \(want.map { $0.jsonText })")
                    break
                }
                s = reduce(s, raw: got).0
            }
        }
    }
}
