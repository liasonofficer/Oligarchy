// Spec v2 constants and tuning knobs (mirrors tools/mve_ref/config.py). Integers only.

public struct Config: Sendable, Equatable {
    public var r0: Int = 100000
    public var growthBp: Int = 200
    public var cash0: Int = 20000
    public var debt0: Int = 0
    public var influence0: Int = 10
    public var influenceCap: Int = 100
    public var heat0: Int = 5
    public var apPerQuarter: Int = 2
    public var quarters: Int = 12
    public var financeActionCap: Int = 16
    public var baseShare: [Int] = [2000, 2000, 3000, 3000]
    public var baseMargin: [Int] = [2000, 1500, 2000, 2200]
    public var defenseTimer: Int = 3
    public var c3PredatoryShareBelow: Int = 2500
    public var counterLobbyShareAbove: Int = 5000
    public var weightStandard: Int = 10000
    public var weightPredatory: Int = 13500
    public var weightGouge: Int = 8000
    public var modPredatoryBp: Int = -800
    public var modGougeBp: Int = 1000
    public var spillPredatoryBp: Int = -400
    public var spillCapBp: Int = -1200
    public var heatPredatory: Int = 3
    public var heatGouge: Int = 6
    public var lambdaBp: Int = 2500
    public var marginMinBp: Int = -3000
    public var marginMaxBp: Int = 6500
    public var smoothNewBp: Int = 6000
    public var smoothPrevBp: Int = 4000
    public var valueFloor: Int = 15000
    public var valueMult: Int = 12
    public var senateMarginBp: Int = 500
    public var synergyBp: Int = 100
    public var conglomerateBp: Int = 400
    public var auditMarginBp: Int = -1000
    public var minorityPayoutBp: Int = 2500
    public var seat1MultBp: Int = 11013
    public var seat2MultBp: Int = 13400
    public var seat2MultHotBp: Int = 17000
    public var seat3MultBp: Int = 9950
    public var seatHotHeat: Int = 50
    public var auditedPriceBp: Int = 8500
    public var seat2Heat: Int = 15
    public var seat2HeatRedivest: Int = 18
    public var seat3Influence: Int = 15
    public var ltvBp: Int = 5982
    public var interestBp: Int = 400
    public var interestHotBp: Int = 600
    public var forcedSaleBp: Int = 7000
    public var captureCost: [Int] = [25, 40, 55]
    public var retainer: [Int] = [2310, 3850, 4620]
    public var powerCap: [Int] = [0, 3, 2]
    public var loyaltyStart: Int = 70
    public var loyaltyCap: Int = 100
    public var loyaltyDecay: Int = 10
    public var loyaltyLoseBelow: Int = 50
    public var counterLobbyLoyalty: Int = 10
    public var recaptureCooldown: Int = 2
    public var reinforceCost: Int = 5000
    public var reinforceGain: Int = 10
    public var auditHeat: Int = 8
    public var auditTimer: Int = 2
    public var quashCost: Int = 8000
    public var quashHeat: [Int] = [15, 10, 5]
    public var subsidyCash: Int = 12000
    public var subsidyHeat: Int = 15
    public var lobbyMin: Int = 1000
    public var lobbyCoef: Int = 225
    public var lobbyHotNum: Int = 10000
    public var lobbyHotDen: Int = 15000
    public var prCost: Int = 8000
    public var prBase: Int = 15
    public var prStep: Int = 3
    public var prFloor: Int = 3
    public var monopolyFloorBp: Int = 4000
    public var monopolySlope: Int = 77
    public var coolingBase: Int = 4
    public var coolingRegulator: Int = 2
    public var dojStart: Int = 60
    public var dojSlopeBp: Int = 300
    public var agShift: Int = 10
    public var indictHeat: Int = 100
    public var divestProceedsBp: Int = 5000
    public var divestHeat: Int = 10
    public var divestLock: Int = 4
    public var tenureScore: Int = 2000
    public var heatScoreWeight: Int = 200
    public var calibration: Bool = false

    public init() {}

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
