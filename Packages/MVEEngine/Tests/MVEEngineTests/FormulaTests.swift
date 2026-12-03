import XCTest
import Foundation
@testable import MVEEngine

final class FormulaTests: XCTestCase {

    private let v2 = Config.specV2
    private let v21 = Config.default

    // MARK: fixture plumbing

    private func vectors(_ preset: String, _ key: String) throws -> [[Any]] {
        let root = try TestPaths.jsonFixture("formula_vectors.json") as! [String: Any]
        let p = root[preset] as! [String: Any]
        return p[key] as! [[Any]]
    }

    private func int(_ v: Any) -> Int { (v as! NSNumber).intValue }
    private func bool(_ v: Any) -> Bool { (v as! NSNumber).boolValue }

    private func presets() -> [(String, Config)] { [("SPEC_V2", v2), ("DEFAULT", v21)] }

    // MARK: spec section 9.1 tests, SPEC_V2

    func testU2_monopolyExcess_specV2() {
        XCTAssertEqual([6000, 4000, 4099, 10000].map { monopolyExcess($0, v2) }, [10, 0, 0, 30])
        XCTAssertEqual(monopolyExcess(1000, v2), 0)
    }

    func testU2_monopolyExcess_v21() {
        XCTAssertEqual([6000, 4000, 4099, 10000].map { monopolyExcess($0, v21) }, [15, 0, 0, 46])
        XCTAssertEqual(monopolyExcess(1000, v21), 0)
    }

    func testU3_lobbyDI() {
        // lobby constants are identical in both presets
        for cfg in [v2, v21] {
            XCTAssertEqual([4000, 10000, 20000].map { lobbyDI($0, 5, cfg) }, [9, 15, 21])
            XCTAssertEqual(lobbyDI(15000, 50, cfg), 15)
        }
    }

    func testU5_c2SeatPrices_specV2() {
        let pb = 36000
        XCTAssertEqual(seatPrice(pb, 1, 5, false, v2), 13200)
        XCTAssertEqual(seatPrice(pb, 2, 5, false, v2), 16800)
        XCTAssertEqual(seatPrice(pb, 2, 49, false, v2), 16800)
        XCTAssertEqual(seatPrice(pb, 2, 50, false, v2), 20400)
        XCTAssertEqual(seatPrice(pb, 3, 5, false, v2), 12000)
        XCTAssertEqual(seatPrice(pb, 1, 5, true, v2), 11220)
    }

    func testU5_c2SeatPrices_v21() {
        let pb = 36000
        XCTAssertEqual(seatPrice(pb, 1, 5, false, v21), 13215)
        XCTAssertEqual(seatPrice(pb, 2, 5, false, v21), 16080)
        XCTAssertEqual(seatPrice(pb, 2, 50, false, v21), 20400)
        XCTAssertEqual(seatPrice(pb, 3, 5, false, v21), 11940)
        XCTAssertEqual(seatPrice(pb, 1, 5, true, v21), 11232)
    }

    func testU6_c3SeatPrices() {
        XCTAssertEqual([1, 2, 3].map { seatPrice(72000, $0, 5, false, v2) }, [26400, 33600, 24000])
        XCTAssertEqual([1, 2, 3].map { seatPrice(72000, $0, 5, false, v21) }, [26431, 32160, 23880])
    }

    func testU7_cheapSeatExploitClosed() {
        let f2 = fund(29110, 2000, v2)
        XCTAssertEqual(f2, 69864)
        XCTAssertEqual(seatPrice(max(15000, f2), 1, 5, false, v2), 25616)
        let f21 = fund(29110, 2000, v21)
        XCTAssertEqual(f21, 69864)
        XCTAssertEqual(seatPrice(max(15000, f21), 1, 5, false, v21), 25647)
    }

    func testU9_dojP_specV2() {
        XCTAssertEqual([60, 61, 75, 99].map { dojP($0, false, v2) }, [0, 200, 3000, 7800])
        XCTAssertEqual([75, 85].map { dojP($0, true, v2) }, [1000, 3000])
        XCTAssertEqual(dojP(200, false, v2), 10000)
        XCTAssertEqual(dojP(10, true, v2), 0)
    }

    func testU9_dojP_v21() {
        XCTAssertEqual([60, 61, 75, 99].map { dojP($0, false, v21) }, [0, 300, 4500, 10000])
        XCTAssertEqual([75, 85].map { dojP($0, true, v21) }, [1500, 4500])
        XCTAssertEqual(dojP(200, false, v21), 10000)
        XCTAssertEqual(dojP(10, true, v21), 0)
    }

    func testU12_prAndQuashAmounts() {
        for cfg in [v2, v21] {
            XCTAssertEqual((0..<6).map { prAmount($0, cfg) }, [15, 12, 9, 6, 3, 3])
            XCTAssertEqual([1, 2, 3].map { quashAmount($0, cfg) }, [15, 10, 5])
            XCTAssertNil(quashAmount(4, cfg))
            XCTAssertNil(quashAmount(0, cfg))
            XCTAssertNil(quashAmount(-1, cfg))
        }
    }

    // MARK: boundaries and negatives (hand-pinned, cross-checked by the generated vectors below)

    func testU2_boundaryAndNegative() {
        // below the floor the excess is clamped at 0, including truncation toward zero of a negative product
        XCTAssertEqual(monopolyExcess(-10000, v2), 0)
        XCTAssertEqual(monopolyExcess(3999, v2), 0)
        XCTAssertEqual(monopolyExcess(4000, v2), 0)
        XCTAssertEqual(monopolyExcess(4200, v2), 1)   // 200*50 = 10000 -> 1
        XCTAssertEqual(monopolyExcess(4199, v2), 0)   // 199*50 = 9950 -> 0
    }

    func testU3_lobbyZeroAndHotScaling() {
        XCTAssertEqual(lobbyDI(0, 5), 0)
        // hot heat scales spend by 2/3: 15000 -> 10000
        XCTAssertEqual(lobbyDI(15000, 50), lobbyDI(10000, 5))
        XCTAssertEqual(lobbyDI(15000, 49), lobbyDI(15000, 0))
    }

    func testU9_dojCapAndNegativeHeat() {
        XCTAssertEqual(dojP(-20, false, v21), 0)
        XCTAssertEqual(dojP(1_000_000, true, v21), 10000)
    }

    func testU5_seatPriceNegativeBasisTruncatesTowardZero() {
        // tdiv(-1,3) == 0 ; tdiv(-4,3) == -1 -> bp(-1, 11000) == tdiv(-11000, 10000) == -1
        XCTAssertEqual(seatPrice(-1, 1, 5, false, v2), 0)
        XCTAssertEqual(seatPrice(-4, 1, 5, false, v2), -1)
        XCTAssertEqual(seatPrice(0, 2, 5, true, v2), 0)
    }

    func testU7_fundNegativeMargin() {
        XCTAssertEqual(fund(100000, -3000, v2), 12 * -30000)
        XCTAssertEqual(fund(-1, 1, v2), 0)
    }

    // MARK: generated vectors (Python reference, Scripts/make_fixtures.py)

    func testU2_vectors() throws {
        for (name, cfg) in presets() {
            let rows = try vectors(name, "monopoly_excess")
            XCTAssertGreaterThan(rows.count, 15)
            for r in rows { XCTAssertEqual(monopolyExcess(int(r[0]), cfg), int(r[1]), "\(name) \(r)") }
        }
    }

    func testU3_vectors() throws {
        for (name, cfg) in presets() {
            let rows = try vectors(name, "lobby_di")
            XCTAssertGreaterThan(rows.count, 50)
            for r in rows { XCTAssertEqual(lobbyDI(int(r[0]), int(r[1]), cfg), int(r[2]), "\(name) \(r)") }
        }
    }

    func testU5_seatPriceVectors() throws {
        for (name, cfg) in presets() {
            let rows = try vectors(name, "seat_price")
            XCTAssertGreaterThan(rows.count, 500)
            for r in rows {
                XCTAssertEqual(seatPrice(int(r[0]), int(r[1]), int(r[2]), bool(r[3]), cfg), int(r[4]), "\(name) \(r)")
            }
        }
    }

    func testU7_fundVectors() throws {
        for (name, cfg) in presets() {
            let rows = try vectors(name, "fund")
            XCTAssertGreaterThan(rows.count, 10)
            for r in rows { XCTAssertEqual(fund(int(r[0]), int(r[1]), cfg), int(r[2]), "\(name) \(r)") }
        }
    }

    func testU9_vectors() throws {
        for (name, cfg) in presets() {
            let rows = try vectors(name, "doj_p")
            XCTAssertGreaterThan(rows.count, 30)
            for r in rows { XCTAssertEqual(dojP(int(r[0]), bool(r[1]), cfg), int(r[2]), "\(name) \(r)") }
        }
    }

    func testU12_vectors() throws {
        for (name, cfg) in presets() {
            let pr = try vectors(name, "pr_amount")
            XCTAssertGreaterThan(pr.count, 10)
            for r in pr { XCTAssertEqual(prAmount(int(r[0]), cfg), int(r[1]), "\(name) \(r)") }
            let q = try vectors(name, "quash_amount")
            XCTAssertGreaterThan(q.count, 5)
            for r in q {
                let expected: Int? = r[1] is NSNull ? nil : int(r[1])
                XCTAssertEqual(quashAmount(int(r[0]), cfg), expected, "\(name) \(r)")
            }
        }
    }
}
