import XCTest
import Foundation
@testable import MVEEngine

final class ArithRNGTests: XCTestCase {

    // MARK: helpers

    private func hex(_ s: String) -> UInt64 {
        guard let v = UInt64(s, radix: 16) else { fatalError("bad hex \(s)") }
        return v
    }

    private func ints(_ row: Any) -> [Int] {
        (row as! [Any]).map { ($0 as! NSNumber).intValue }
    }

    // MARK: U1

    func testU1_tdivTruncatesTowardZero() {
        XCTAssertEqual(tdiv(-1307500, 10000), -130)
        XCTAssertEqual(tdiv(7, 2), 3)
        XCTAssertEqual(tdiv(-7, 2), -3)
        XCTAssertEqual(tdiv(7, -2), -3)
        XCTAssertEqual(tdiv(-7, -2), 3)
        XCTAssertEqual(tdiv(0, 5), 0)
    }

    func testU1_bpSingleTruncation() {
        XCTAssertEqual(bp(100000, 2000), 20000)
        XCTAssertEqual(bp(-13075, 1000), -1307)
        XCTAssertEqual(bp(-1307500, 1), -130)
    }

    func testU1_int64GuardBoundary() {
        // Guarded product stays valid at the edge (Python: bp(2**40, 2**22) == tdiv(2**62, 10000)).
        XCTAssertEqual(bp(1 << 40, 1 << 22), tdiv(1 << 62, 10000))
        // Python rejects the product at 2**63 or above; Swift traps there (not testable in-process),
        // so assert the largest legal product instead.
        XCTAssertEqual(bp(Int.max, 1), tdiv(Int.max, 10000))
        XCTAssertEqual(bp(-(Int.max), 1), -tdiv(Int.max, 10000))
    }

    func testU1_isqrtAndClamp() {
        XCTAssertEqual([0, 1, 3, 4, 450].map(isqrtFloor), [0, 1, 1, 2, 21])
        for n in 0..<2000 {
            let r = isqrtFloor(n)
            XCTAssertTrue(r * r <= n && (r + 1) * (r + 1) > n, "isqrtFloor(\(n))")
        }
        XCTAssertEqual(isqrtFloor(Int.max), 3_037_000_499)
        XCTAssertEqual(clamp(-5, 0, 10), 0)
        XCTAssertEqual(clamp(15, 0, 10), 10)
        XCTAssertEqual(clamp(5, 0, 10), 5)
    }

    func testU1_parityVectorsFromPython() throws {
        let v = try TestPaths.jsonFixture("arith_vectors.json") as! [String: Any]
        let tdivRows = v["tdiv"] as! [Any]
        XCTAssertGreaterThan(tdivRows.count, 100)
        for row in tdivRows {
            let r = ints(row)
            XCTAssertEqual(tdiv(r[0], r[1]), r[2], "tdiv(\(r[0]), \(r[1]))")
        }
        let bpRows = v["bp"] as! [Any]
        XCTAssertGreaterThan(bpRows.count, 100)
        for row in bpRows {
            let r = ints(row)
            XCTAssertEqual(bp(r[0], r[1]), r[2], "bp(\(r[0]), \(r[1]))")
        }
        for row in v["isqrt"] as! [Any] {
            let r = ints(row)
            XCTAssertEqual(isqrtFloor(r[0]), r[1], "isqrtFloor(\(r[0]))")
        }
        for row in v["clamp"] as! [Any] {
            let r = ints(row)
            XCTAssertEqual(clamp(r[0], r[1], r[2]), r[3])
        }
    }

    // MARK: U18

    func testU18_seed0FirstOutput() {
        var rng = SplitMix64(state: 0)
        XCTAssertEqual(rng.next(), 0xE220A8397B1DCDAF)
    }

    func testU18_first1000OutputsMatchPythonFixture() throws {
        let url = TestPaths.refDir.appendingPathComponent("tests/fixtures/splitmix64_first1000.json")
        let obj = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: [String]]
        XCTAssertEqual(Set(obj.keys), ["0", "1", String(UInt64(1) << 63)])
        for (seedText, expected) in obj {
            XCTAssertEqual(expected.count, 1000)
            var rng = SplitMix64(state: UInt64(seedText)!)
            for (k, hexText) in expected.enumerated() {
                XCTAssertEqual(rng.next(), hex(hexText), "seed \(seedText) output \(k)")
            }
        }
    }

    func testU18_boundedThresholdFor10000Is1616() {
        // t = 2^64 mod 10000 computed the way the implementation does.
        XCTAssertEqual((0 &- UInt64(10000)) % 10000, 1616)
    }

    func testU18_nextBoundedAndShuffleVectorsFromPython() throws {
        let v = try TestPaths.jsonFixture("splitmix_vectors.json") as! [String: Any]
        for entry in v["next"] as! [[String: Any]] {
            var rng = SplitMix64(state: hex(entry["seed"] as! String))
            for (k, h) in (entry["out"] as! [String]).enumerated() {
                XCTAssertEqual(rng.next(), hex(h), "next seed \(entry["seed"]!) #\(k)")
            }
            XCTAssertEqual(rng.state, hex(entry["state"] as! String))
        }
        let bounded = v["bounded"] as! [[String: Any]]
        XCTAssertGreaterThan(bounded.count, 40)
        for entry in bounded {
            var rng = SplitMix64(state: hex(entry["seed"] as! String))
            let n = hex(entry["n"] as! String)
            for (k, h) in (entry["out"] as! [String]).enumerated() {
                XCTAssertEqual(rng.bounded(n), hex(h), "bounded seed \(entry["seed"]!) n \(n) #\(k)")
            }
            XCTAssertEqual(rng.state, hex(entry["state"] as! String))
        }
        for entry in v["shuffle12"] as! [[String: Any]] {
            var rng = SplitMix64(state: hex(entry["seed"] as! String))
            XCTAssertEqual(shuffle12(&rng), ints(entry["deck"]!))
            XCTAssertEqual(rng.state, hex(entry["state"] as! String))
        }
    }

    func testU18_shuffle12ConsumesExactlyElevenBoundedDraws() {
        var a = SplitMix64(state: 1)
        let deck = shuffle12(&a)
        var b = SplitMix64(state: 1)
        var manual = Array(1...12)
        for i in stride(from: 11, through: 1, by: -1) {
            let j = Int(b.bounded(UInt64(i + 1)))
            manual.swapAt(i, j)
        }
        XCTAssertEqual(a.state, b.state)
        XCTAssertEqual(deck, manual)
        XCTAssertEqual(Set(deck), Set(1...12))
    }
}
