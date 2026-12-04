// Spec v2 constants and tuning knobs (mirrors tools/mve_ref/config.py). Integers only.

public struct Config: Sendable, Equatable {
    public internal(set) var r0: Int = 100000
    public internal(set) var growthBp: Int = 200
    public internal(set) var cash0: Int = 20000
    public internal(set) var debt0: Int = 0
    public internal(set) var influence0: Int = 10
    public internal(set) var influenceCap: Int = 100
    public internal(set) var heat0: Int = 5
    public internal(set) var apPerQuarter: Int = 2
    public internal(set) var quarters: Int = 12
    public internal(set) var financeActionCap: Int = 16
    public internal(set) var baseShare: [Int] = [2000, 2000, 3000, 3000]
    public internal(set) var baseMargin: [Int] = [2000, 1500, 2000, 2200]
    public internal(set) var defenseTimer: Int = 3
    public internal(set) var c3PredatoryShareBelow: Int = 2500
    public internal(set) var counterLobbyShareAbove: Int = 5000
    public internal(set) var weightStandard: Int = 10000
    public internal(set) var weightPredatory: Int = 13500
    public internal(set) var weightGouge: Int = 8000
    public internal(set) var modPredatoryBp: Int = -800
    public internal(set) var modGougeBp: Int = 1000
    public internal(set) var spillPredatoryBp: Int = -400
    public internal(set) var spillCapBp: Int = -1200
    public internal(set) var heatPredatory: Int = 3
    public internal(set) var heatGouge: Int = 6
    public internal(set) var lambdaBp: Int = 2500
    public internal(set) var marginMinBp: Int = -3000
    public internal(set) var marginMaxBp: Int = 6500
    public internal(set) var smoothNewBp: Int = 6000
    public internal(set) var smoothPrevBp: Int = 4000
    public internal(set) var valueFloor: Int = 15000
    public internal(set) var valueMult: Int = 12
    public internal(set) var senateMarginBp: Int = 500
    public internal(set) var synergyBp: Int = 100
    public internal(set) var conglomerateBp: Int = 400
    public internal(set) var auditMarginBp: Int = -1000
    public internal(set) var minorityPayoutBp: Int = 2500
    public internal(set) var seat1MultBp: Int = 11013
    public internal(set) var seat2MultBp: Int = 13400
    public internal(set) var seat2MultHotBp: Int = 17000
    public internal(set) var seat3MultBp: Int = 9950
    public internal(set) var seatHotHeat: Int = 50
    public internal(set) var auditedPriceBp: Int = 8500
    public internal(set) var seat2Heat: Int = 15
    public internal(set) var seat2HeatRedivest: Int = 18
    public internal(set) var seat3Influence: Int = 15
    public internal(set) var ltvBp: Int = 5982
    public internal(set) var interestBp: Int = 400
    public internal(set) var interestHotBp: Int = 600
    public internal(set) var forcedSaleBp: Int = 7000
    public internal(set) var captureCost: [Int] = [25, 40, 55]
    public internal(set) var retainer: [Int] = [2310, 3850, 4620]
    public internal(set) var powerCap: [Int] = [0, 3, 2]
    public internal(set) var loyaltyStart: Int = 70
    public internal(set) var loyaltyCap: Int = 100
    public internal(set) var loyaltyDecay: Int = 10
    public internal(set) var loyaltyLoseBelow: Int = 50
    public internal(set) var counterLobbyLoyalty: Int = 10
    public internal(set) var recaptureCooldown: Int = 2
    public internal(set) var reinforceCost: Int = 5000
    public internal(set) var reinforceGain: Int = 10
    public internal(set) var auditHeat: Int = 8
    public internal(set) var auditTimer: Int = 2
    public internal(set) var quashCost: Int = 8000
    public internal(set) var quashHeat: [Int] = [15, 10, 5]
    public internal(set) var subsidyCash: Int = 12000
    public internal(set) var subsidyHeat: Int = 15
    public internal(set) var lobbyMin: Int = 1000
    public internal(set) var lobbyCoef: Int = 225
    public internal(set) var lobbyHotNum: Int = 10000
    public internal(set) var lobbyHotDen: Int = 15000
    public internal(set) var prCost: Int = 8000
    public internal(set) var prBase: Int = 15
    public internal(set) var prStep: Int = 3
    public internal(set) var prFloor: Int = 3
    public internal(set) var monopolyFloorBp: Int = 4000
    public internal(set) var monopolySlope: Int = 77
    public internal(set) var coolingBase: Int = 4
    public internal(set) var coolingRegulator: Int = 2
    public internal(set) var dojStart: Int = 60
    public internal(set) var dojSlopeBp: Int = 300
    public internal(set) var agShift: Int = 10
    public internal(set) var indictHeat: Int = 100
    public internal(set) var divestProceedsBp: Int = 5000
    public internal(set) var divestHeat: Int = 10
    public internal(set) var divestLock: Int = 4
    public internal(set) var tenureScore: Int = 2000
    public internal(set) var heatScoreWeight: Int = 200
    public internal(set) var calibration: Bool = false

    init() {}

    public static let `default` = Config()

    /// Original spec v2 values. reinforceGain is pinned explicitly (v2.2 default is 10).
    public static let specV2: Config = {
        var c = Config()
        c.synergyBp = 200
        c.seat1MultBp = 11000
        c.seat2MultBp = 14000
        c.seat3MultBp = 10000
        c.retainer = [1500, 2500, 3000]
        c.heatScoreWeight = 1000
        c.dojSlopeBp = 200
        c.monopolySlope = 50
        c.seat2Heat = 12
        c.coolingBase = 3
        c.ltvBp = 5000
        c.conglomerateBp = 0
        c.reinforceGain = 25
        return c
    }()

    /// Canonical JSON object in Python sorted-key order (snake_case names).
    public func canonicalDump() -> String {
        var items: [(String, String)] = []
        items.append(("r0", String(r0)))
        items.append(("growth_bp", String(growthBp)))
        items.append(("cash0", String(cash0)))
        items.append(("debt0", String(debt0)))
        items.append(("influence0", String(influence0)))
        items.append(("influence_cap", String(influenceCap)))
        items.append(("heat0", String(heat0)))
        items.append(("ap_per_quarter", String(apPerQuarter)))
        items.append(("quarters", String(quarters)))
        items.append(("finance_action_cap", String(financeActionCap)))
        items.append(("base_share", jsonIntArray(baseShare)))
        items.append(("base_margin", jsonIntArray(baseMargin)))
        items.append(("defense_timer", String(defenseTimer)))
        items.append(("c3_predatory_share_below", String(c3PredatoryShareBelow)))
        items.append(("counter_lobby_share_above", String(counterLobbyShareAbove)))
        items.append(("weight_standard", String(weightStandard)))
        items.append(("weight_predatory", String(weightPredatory)))
        items.append(("weight_gouge", String(weightGouge)))
        items.append(("mod_predatory_bp", String(modPredatoryBp)))
        items.append(("mod_gouge_bp", String(modGougeBp)))
        items.append(("spill_predatory_bp", String(spillPredatoryBp)))
        items.append(("spill_cap_bp", String(spillCapBp)))
        items.append(("heat_predatory", String(heatPredatory)))
        items.append(("heat_gouge", String(heatGouge)))
        items.append(("lambda_bp", String(lambdaBp)))
        items.append(("margin_min_bp", String(marginMinBp)))
        items.append(("margin_max_bp", String(marginMaxBp)))
        items.append(("smooth_new_bp", String(smoothNewBp)))
        items.append(("smooth_prev_bp", String(smoothPrevBp)))
        items.append(("value_floor", String(valueFloor)))
        items.append(("value_mult", String(valueMult)))
        items.append(("senate_margin_bp", String(senateMarginBp)))
        items.append(("synergy_bp", String(synergyBp)))
        items.append(("conglomerate_bp", String(conglomerateBp)))
        items.append(("audit_margin_bp", String(auditMarginBp)))
        items.append(("minority_payout_bp", String(minorityPayoutBp)))
        items.append(("seat1_mult_bp", String(seat1MultBp)))
        items.append(("seat2_mult_bp", String(seat2MultBp)))
        items.append(("seat2_mult_hot_bp", String(seat2MultHotBp)))
        items.append(("seat3_mult_bp", String(seat3MultBp)))
        items.append(("seat_hot_heat", String(seatHotHeat)))
        items.append(("audited_price_bp", String(auditedPriceBp)))
        items.append(("seat2_heat", String(seat2Heat)))
        items.append(("seat2_heat_redivest", String(seat2HeatRedivest)))
        items.append(("seat3_influence", String(seat3Influence)))
        items.append(("ltv_bp", String(ltvBp)))
        items.append(("interest_bp", String(interestBp)))
        items.append(("interest_hot_bp", String(interestHotBp)))
        items.append(("forced_sale_bp", String(forcedSaleBp)))
        items.append(("capture_cost", jsonIntArray(captureCost)))
        items.append(("retainer", jsonIntArray(retainer)))
        items.append(("power_cap", jsonIntArray(powerCap)))
        items.append(("loyalty_start", String(loyaltyStart)))
        items.append(("loyalty_cap", String(loyaltyCap)))
        items.append(("loyalty_decay", String(loyaltyDecay)))
        items.append(("loyalty_lose_below", String(loyaltyLoseBelow)))
        items.append(("counter_lobby_loyalty", String(counterLobbyLoyalty)))
        items.append(("recapture_cooldown", String(recaptureCooldown)))
        items.append(("reinforce_cost", String(reinforceCost)))
        items.append(("reinforce_gain", String(reinforceGain)))
        items.append(("audit_heat", String(auditHeat)))
        items.append(("audit_timer", String(auditTimer)))
        items.append(("quash_cost", String(quashCost)))
        items.append(("quash_heat", jsonIntArray(quashHeat)))
        items.append(("subsidy_cash", String(subsidyCash)))
        items.append(("subsidy_heat", String(subsidyHeat)))
        items.append(("lobby_min", String(lobbyMin)))
        items.append(("lobby_coef", String(lobbyCoef)))
        items.append(("lobby_hot_num", String(lobbyHotNum)))
        items.append(("lobby_hot_den", String(lobbyHotDen)))
        items.append(("pr_cost", String(prCost)))
        items.append(("pr_base", String(prBase)))
        items.append(("pr_step", String(prStep)))
        items.append(("pr_floor", String(prFloor)))
        items.append(("monopoly_floor_bp", String(monopolyFloorBp)))
        items.append(("monopoly_slope", String(monopolySlope)))
        items.append(("cooling_base", String(coolingBase)))
        items.append(("cooling_regulator", String(coolingRegulator)))
        items.append(("doj_start", String(dojStart)))
        items.append(("doj_slope_bp", String(dojSlopeBp)))
        items.append(("ag_shift", String(agShift)))
        items.append(("indict_heat", String(indictHeat)))
        items.append(("divest_proceeds_bp", String(divestProceedsBp)))
        items.append(("divest_heat", String(divestHeat)))
        items.append(("divest_lock", String(divestLock)))
        items.append(("tenure_score", String(tenureScore)))
        items.append(("heat_score_weight", String(heatScoreWeight)))
        items.append(("calibration", calibration ? "true" : "false"))
        items.sort { $0.0 < $1.0 }
        var s = "{"
        var first = true
        for (k, v) in items {
            if !first { s += "," }
            first = false
            s += "\"" + k + "\":" + v
        }
        return s + "}"
    }
}

func jsonIntArray(_ a: [Int]) -> String {
    var s = "["
    var first = true
    for x in a {
        if !first { s += "," }
        first = false
        s += String(x)
    }
    return s + "]"
}
