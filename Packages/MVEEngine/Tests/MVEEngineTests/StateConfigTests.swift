import XCTest
@testable import MVEEngine

final class StateConfigTests: XCTestCase {
    func testStateConfig_configDumpsMatchFixture() throws {
        let data = try TestPaths.fixture("config_dump.json")
        let expected = String(decoding: data, as: UTF8.self)
        let actual = "{\"DEFAULT\":" + Config.default.canonicalDump()
            + ",\"SPEC_V2\":" + Config.specV2.canonicalDump() + "}\n"
        XCTAssertEqual(actual, expected)
    }

    func testStateConfig_reinforceGainPresets() {
        XCTAssertEqual(Config.default.reinforceGain, 10)
        XCTAssertEqual(Config.specV2.reinforceGain, 25)
    }

    func testStateConfig_canonicalStatesAndHashes() throws {
        let text = String(decoding: try TestPaths.fixture("canonical_states.jsonl"), as: UTF8.self)
        XCTAssertTrue(text.hasSuffix("\n"))
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        XCTAssertEqual(lines.count, 15)
        for line in lines {
            let obj = try JSONSerialization.jsonObject(with: Data(line.utf8)) as! [String: Any]
            let preset = obj["preset"] as! String
            let cfg: Config = preset == "DEFAULT" ? .default : .specV2
            let seedText = (obj["seed"] as! NSNumber).stringValue
            let seed = UInt64(seedText)!
            let deck = (obj["deck"] as? [Int])
            let st = newGame(seed: seed, config: cfg, deck: deck)
            XCTAssertEqual(canonicalJSON(st), obj["canonical"] as! String, "\(preset) seed \(seedText)")
            XCTAssertEqual(stateHash(st), obj["hash"] as! String, "\(preset) seed \(seedText)")
        }
    }

    func testU4_startStateSpecV2() {
        let st = newGame(seed: 1, config: .specV2)
        var total = 0
        for f in st.firms { total += f.share }
        XCTAssertEqual(total, 10000)
        XCTAssertEqual(st.firms.map { $0.pi }, [4000, 3000, 6000, 6600])
        XCTAssertEqual(st.firms.map { $0.v }, [48000, 36000, 72000, 79200])
        // C1 equity 32000 = V (48000) * 2 of 3 seats (spec 9.1 U4; the D_max part is S4).
        XCTAssertEqual(tdiv(st.firms[0].v * st.firms[0].seats, 3), 32000)
        XCTAssertEqual(st.cash, 20000)
        XCTAssertEqual(st.firms[0].seats, 2)
    }

    func testStateConfig_replayTwiceSameHash() {
        XCTAssertEqual(stateHash(newGame(seed: 1, config: .specV2)), stateHash(newGame(seed: 1, config: .specV2)))
    }
}
