import XCTest
import Foundation
@testable import MVEEngine

/// Builds a GameState from a JSON override spec written by Scripts/make_fixtures.py (`_state_from`):
/// newGame(seed spec["seed"] or 1) + top / firms / offices / pr_log overrides + optional rng_hex.
enum StateSpec {
    static func int(_ v: Any) -> Int { (v as! NSNumber).intValue }

    static func preset(_ name: String) -> Config { name == "SPEC_V2" ? Config.specV2 : Config.default }

    static func state(_ spec: [String: Any], _ presetName: String, file: StaticString = #filePath, line: UInt = #line) -> GameState {
        let seed = (spec["seed"] as? NSNumber)?.uint64Value ?? 1
        var s = newGame(seed: seed, config: preset(presetName))
        for (k, v) in (spec["top"] as? [String: Any]) ?? [:] {
            if k == "pr_log" {
                s.prLog = (v as! [NSNumber]).map { $0.intValue }
                continue
            }
            let n = int(v)
            switch k {
            case "cash": s.cash = n
            case "debt": s.debt = n
            case "influence": s.influence = n
            case "heat": s.heat = n
            case "q": s.q = n
            case "ap": s.ap = n
            case "finance_actions": s.financeActions = n
            case "growth_bp": s.growthBp = n
            case "growth_timer": s.growthTimer = n
            case "ltv_bp": s.ltvBp = n
            case "ltv_timer": s.ltvTimer = n
            case "s_ctrl_last": s.sCtrlLast = n
            case "quash_uses": s.quashUses = n
            case "subsidy_uses": s.subsidyUses = n
            case "r_t": s.rT = n
            case "bankrupt": s.bankrupt = n
            case "indicted": s.indicted = n
            case "score": s.score = n
            default: XCTFail("unknown top key \(k)", file: file, line: line)
            }
        }
        for (i, d) in ((spec["firms"] as? [[String: Any]]) ?? []).enumerated() {
            for (k, v) in d {
                let n = int(v)
                switch k {
                case "share": s.firms[i].share = n
                case "seats": s.firms[i].seats = n
                case "stance": s.firms[i].stance = n
                case "v": s.firms[i].v = n
                case "vc": s.firms[i].vc = n
                case "fund": s.firms[i].fund = n
                case "pi_prev": s.firms[i].piPrev = n
                case "audit_timer": s.firms[i].auditTimer = n
                case "defense_timer": s.firms[i].defenseTimer = n
                case "divest_lock": s.firms[i].divestLock = n
                case "ever_divested": s.firms[i].everDivested = n
                case "boost": s.firms[i].boost = n
                case "boost_timer": s.firms[i].boostTimer = n
                case "event_mod": s.firms[i].eventMod = n
                case "event_mod_timer": s.firms[i].eventModTimer = n
                default: XCTFail("unknown firm key \(k)", file: file, line: line)
                }
            }
        }
        for (i, d) in ((spec["offices"] as? [[String: Any]]) ?? []).enumerated() {
            for (k, v) in d {
                let n = int(v)
                switch k {
                case "held": s.offices[i].held = n
                case "loyalty": s.offices[i].loyalty = n
                case "retainer_on": s.offices[i].retainerOn = n
                case "paid": s.offices[i].paid = n
                case "tenure": s.offices[i].tenure = n
                case "cooldown": s.offices[i].cooldown = n
                case "uses": s.offices[i].uses = n
                case "used_this_q": s.offices[i].usedThisQ = n
                default: XCTFail("unknown office key \(k)", file: file, line: line)
                }
            }
        }
        if let h = spec["rng_hex"] as? String { s.rngState = UInt64(h, radix: 16)! }
        return s
    }
}
