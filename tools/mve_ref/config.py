"""All spec v2 constants and tuning knobs. Integers only.

Defaults are the round-3 tuned values (PO decision 12, plan section 15). `SPEC_V2` is the original
spec v2 configuration (spec-pinned tests build their state from it).
"""
from dataclasses import dataclass


@dataclass(frozen=True)
class Config:
    # 6.1 start state
    r0: int = 100000
    growth_bp: int = 200
    cash0: int = 20000
    debt0: int = 0
    influence0: int = 10
    influence_cap: int = 100
    heat0: int = 5
    ap_per_quarter: int = 2
    quarters: int = 12
    finance_action_cap: int = 16
    # 6.2 firms: baseline share (bp), base margin (bp)
    base_share: tuple = (2000, 2000, 3000, 3000)
    base_margin: tuple = (2000, 1500, 2000, 2200)
    defense_timer: int = 3
    c3_predatory_share_below: int = 2500
    counter_lobby_share_above: int = 5000
    # 6.3 stances: weight P, margin mod, spillover, heat per controlled firm
    weight_standard: int = 10000
    weight_predatory: int = 13500
    weight_gouge: int = 8000
    mod_predatory_bp: int = -800
    mod_gouge_bp: int = 1000
    spill_predatory_bp: int = -400
    spill_cap_bp: int = -1200
    heat_predatory: int = 3
    heat_gouge: int = 6
    lambda_bp: int = 2500
    # 6.4 margin, valuation
    margin_min_bp: int = -3000
    margin_max_bp: int = 6500
    smooth_new_bp: int = 6000
    smooth_prev_bp: int = 4000
    value_floor: int = 15000
    value_mult: int = 12
    senate_margin_bp: int = 500
    synergy_bp: int = 100
    conglomerate_bp: int = 400  # extra synergy per controlled firm beyond 2 (PO decision 8); 0 = off
    audit_margin_bp: int = -1000
    minority_payout_bp: int = 2500
    # 6.5 seats
    seat1_mult_bp: int = 11013
    seat2_mult_bp: int = 13400
    seat2_mult_hot_bp: int = 17000
    seat3_mult_bp: int = 9950
    seat_hot_heat: int = 50
    audited_price_bp: int = 8500
    seat2_heat: int = 15
    seat2_heat_redivest: int = 18
    seat3_influence: int = 15
    # 6.6 credit
    ltv_bp: int = 5982
    interest_bp: int = 400
    interest_hot_bp: int = 600
    forced_sale_bp: int = 7000
    # 6.7 offices: capture cost, retainer, run cap (0 = none)
    capture_cost: tuple = (25, 40, 55)
    retainer: tuple = (2310, 3850, 4620)
    power_cap: tuple = (0, 3, 2)
    loyalty_start: int = 70
    loyalty_cap: int = 100
    loyalty_decay: int = 10
    loyalty_lose_below: int = 50
    counter_lobby_loyalty: int = 10
    recapture_cooldown: int = 2
    reinforce_cost: int = 5000
    reinforce_gain: int = 10
    audit_heat: int = 8
    audit_timer: int = 2
    quash_cost: int = 8000
    quash_heat: tuple = (15, 10, 5)
    subsidy_cash: int = 12000
    subsidy_heat: int = 15
    lobby_min: int = 1000
    lobby_coef: int = 225
    lobby_hot_num: int = 10000
    lobby_hot_den: int = 15000
    pr_cost: int = 8000
    pr_base: int = 15
    pr_step: int = 3
    pr_floor: int = 3
    # 6.8 heat and DOJ
    monopoly_floor_bp: int = 4000
    monopoly_slope: int = 77
    cooling_base: int = 4
    cooling_regulator: int = 2
    doj_start: int = 60
    doj_slope_bp: int = 300
    ag_shift: int = 10
    indict_heat: int = 100
    divest_proceeds_bp: int = 5000
    divest_heat: int = 10
    divest_lock: int = 4
    # 6.11 scoring
    tenure_score: int = 2000
    heat_score_weight: int = 200
    # debug and calibration
    calibration: bool = False


DEFAULT = Config()

# Original spec v2 values (pre PO decision 12). Used by spec-pinned unit tests.
SPEC_V2 = Config(synergy_bp=200, seat1_mult_bp=11000, seat2_mult_bp=14000, seat3_mult_bp=10000,
                 retainer=(1500, 2500, 3000), heat_score_weight=1000, doj_slope_bp=200, monopoly_slope=50,
                 seat2_heat=12, cooling_base=3, ltv_bp=5000, conglomerate_bp=0,
                 reinforce_gain=25)
