# Plutocracy MVE Monte Carlo report

## Provenance

- seeds: 1-1000
- bots: conservative, political, aggressive, sentinel_a, sentinel_b, sentinel_c, sentinel_d, sentinel_e, sentinel_f, political_v2, aggressive_v2
- main bots (roles safe, political, aggressive): conservative, political_v2, aggressive_v2
- knob overrides differing from defaults: none
- config: r0=100000, growth_bp=200, cash0=20000, debt0=0, influence0=10, influence_cap=100, heat0=5, ap_per_quarter=2, quarters=12, finance_action_cap=16, base_share=2000,2000,3000,3000, base_margin=2000,1500,2000,2200, defense_timer=3, c3_predatory_share_below=2500, counter_lobby_share_above=5000, weight_standard=10000, weight_predatory=13500, weight_gouge=8000, mod_predatory_bp=-800, mod_gouge_bp=1000, spill_predatory_bp=-400, spill_cap_bp=-1200, heat_predatory=3, heat_gouge=6, lambda_bp=2500, margin_min_bp=-3000, margin_max_bp=6500, smooth_new_bp=6000, smooth_prev_bp=4000, value_floor=15000, value_mult=12, senate_margin_bp=500, synergy_bp=200, conglomerate_bp=0, audit_margin_bp=-1000, minority_payout_bp=2500, seat1_mult_bp=11000, seat2_mult_bp=14000, seat2_mult_hot_bp=17000, seat3_mult_bp=10000, seat_hot_heat=50, audited_price_bp=8500, seat2_heat=12, seat2_heat_redivest=18, seat3_influence=15, ltv_bp=5000, interest_bp=400, interest_hot_bp=600, forced_sale_bp=7000, capture_cost=25,40,55, retainer=1500,2500,3000, power_cap=0,3,2, loyalty_start=70, loyalty_cap=100, loyalty_decay=10, loyalty_lose_below=50, counter_lobby_loyalty=10, recapture_cooldown=2, reinforce_cost=5000, reinforce_gain=25, audit_heat=8, audit_timer=2, quash_cost=8000, quash_heat=15,10,5, subsidy_cash=12000, subsidy_heat=15, lobby_min=1000, lobby_coef=225, lobby_hot_num=10000, lobby_hot_den=15000, pr_cost=8000, pr_base=15, pr_step=3, pr_floor=3, monopoly_floor_bp=4000, monopoly_slope=50, cooling_base=3, cooling_regulator=2, doj_start=60, doj_slope_bp=200, ag_shift=10, indict_heat=100, divest_proceeds_bp=5000, divest_heat=10, divest_lock=4, tenure_score=2000, heat_score_weight=1000, calibration=0
- state_hash of the final state of the first seed (paired seeds, D10):
  - conservative seed 1: f8fa67dd61d7eac398d9b8c82646cbe0324bf2a7e888222683d1f01e13edfeb9
  - political seed 1: fb46554d8c9f1484f8e78bd9fdf72422095a9baa0a4cbcaabee82918477fa8f6
  - aggressive seed 1: 04eb8e17c458af66c2efd276cdd753f113294b7c088bfc44d02f1636e432fc8f
  - sentinel_a seed 1: 367af4997d5ee558aad35a6328137e0f7ff860aa1dc8ea804e7c9e7ae1129212
  - sentinel_b seed 1: 348a1750567f7000a6bdd7b4f9eef74b58fcc7982c8cb0e8e14985a31d0bb412
  - sentinel_c seed 1: 3d3d7eb12b93f542836e680ef6e8d04cc753c83c6b345401f2be52f5129bf6df
  - sentinel_d seed 1: 2d717c89b974faddcf8e0b356ed2bc2250e17eb2eae29e3a1881056e65b9172a
  - sentinel_e seed 1: 6994e2abfac49c09e9374af8e6084a06b8daef152800a0e6795d9fb8b9f10814
  - sentinel_f seed 1: b0948d0748baf8803925a57bae7802ddf948246b97d7e07918bb32951f57ae32
  - political_v2 seed 1: 6ce4707e1e41b6b156c08335ba53540332766a4019cccad54a8054897a8e463e
  - aggressive_v2 seed 1: 7e8252399443f819fb10043da8c84bebde6b5393b5a0934c682a29c394df088c

## Per-bot statistics (scores and money in $k; scores are integers; lost runs score min(0, score at loss) and are included)

| bot | n | mean | median | P10 | P90 | max | survival | indicted | bankrupt | >=1 divest | >=1 margin sale | top-score share (paired, main 3) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| conservative | 1000 | 94427 | 95043 | 90812 | 97113 | 99036 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| political | 1000 | 72099 | 72159 | 60968 | 82990 | 91667 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| aggressive | 1000 | -28239 | -27365 | -55356 | -1233 | 21837 | 93.50% | 6.10% | 0.40% | 74.30% | 37.50% | - |
| sentinel_a | 1000 | 52448 | 52596 | 50637 | 54044 | 55313 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_b | 1000 | 82509 | 83026 | 76599 | 88979 | 92051 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_c | 1000 | 81842 | 82448 | 78942 | 83792 | 84943 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_d | 1000 | 58444 | 58125 | 53762 | 63802 | 71182 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_e | 1000 | 127018 | 128066 | 121302 | 131232 | 133650 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_f | 1000 | 101771 | 103109 | 91349 | 109816 | 124442 | 100.00% | 0.00% | 0.00% | 0.00% | 1.20% | - |
| political_v2 | 1000 | 136630 | 138200 | 120313 | 150245 | 161697 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% |
| aggressive_v2 | 1000 | -3678 | -4792 | -34928 | 29175 | 45016 | 87.20% | 12.60% | 0.20% | 71.20% | 21.70% | 0.00% |

Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every tied bot (A16), so shares can sum to more than 100%.

## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)

| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |
|---|---|---|---|---|---|
| conservative | 1000 | 0 | 0.00% | 95043 | 97113 |
| political | 1000 | 0 | 0.00% | 72159 | 82990 |
| aggressive | 935 | 846 | 90.48% | -26119 | -438 |
| sentinel_a | 1000 | 0 | 0.00% | 52596 | 54044 |
| sentinel_b | 1000 | 0 | 0.00% | 83026 | 88979 |
| sentinel_c | 1000 | 0 | 0.00% | 82448 | 83792 |
| sentinel_d | 1000 | 0 | 0.00% | 58125 | 63802 |
| sentinel_e | 1000 | 0 | 0.00% | 128066 | 131232 |
| sentinel_f | 1000 | 0 | 0.00% | 103109 | 109816 |
| political_v2 | 1000 | 0 | 0.00% | 138200 | 150245 |
| aggressive_v2 | 872 | 474 | 54.35% | -1436 | 30481 |

Note: lost runs (indicted or bankrupt) score min(0, S), where S is the normal score formula on the state at the moment of loss (product-owner decision replacing spec 6.11's 'lost run = 0'), so a loss never outscores the same position kept alive. The survivor-only columns show survivors separately.

## M6 calibration (C1 always Predatory, events and AI reactions off)

| quarter | C1 share mean | min | max | seeds |
|---|---|---|---|---|
| Q1 | 23.93% | 23.93% | 23.93% | 1000 |
| Q2 | 27.38% | 27.38% | 27.38% | 1000 |
| Q3 | 30.32% | 30.32% | 30.32% | 1000 |
| Q4 | 32.78% | 32.78% | 32.78% | 1000 |
| Q5 | 34.80% | 34.80% | 34.80% | 1000 |
| Q6 | 36.43% | 36.43% | 36.43% | 1000 |
| Q7 | 37.74% | 37.74% | 37.74% | 1000 |
| Q8 | 38.78% | 38.78% | 38.78% | 1000 |
| Q9 | 39.60% | 39.60% | 39.60% | 1000 |
| Q10 | 40.24% | 40.24% | 40.24% | 1000 |
| Q11 | 40.73% | 40.73% | 40.73% | 1000 |
| Q12 | 41.12% | 41.12% | 41.12% | 1000 |

Seed-independent (min == max at every quarter): yes
Runs that lost C1 control (divestiture or margin sale) before the end: 0 of 1000
Runs that ended early (indicted or bankrupt): 0 of 1000

M6 targets used: lambda_bp=2500, base_share[0]=2000; spec 8.2 recurrence s' = (1 - lambda) x 1.35 s / (1 + 0.35 s) + lambda x b, evaluated in integer fixed point (scale 10^12, floor division), s0 = b = base_share[0], then rounded half up to the spec table's 0.1 pp precision (10 bp).

| quarter | spec 8.2 target | measured | delta |
|---|---|---|---|
| Q4 | 32.70% | 32.78% | +0.08 pp |
| Q8 | 38.70% | 38.78% | +0.08 pp |
| Q12 | 41.00% | 41.12% | +0.12 pp |

## Verdicts (mechanical; ties count as first/highest/lowest per A16)

| id | check | measured | threshold | result |
|---|---|---|---|---|
| M1 | Conservative survival | 100.00% | >= 98.00% | PASS |
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=97113 P=150245 A=29175 | C <= P and C <= A | FAIL |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=99036 P=161697 A=45016 | C <= P and C <= A | FAIL |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=95043 P=138200 (100xC=9504300, 50xP=6910000, 80xP=11056000) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=95043 P=138200 A=-4792 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=120313 C=90812 | P >= C | PASS |
| M3 | Aggressive P90 highest of 3 (ties count) | C=97113 P=150245 A=29175 | A >= C and A >= P | FAIL |
| M3 | Aggressive max highest of 3 (ties count) | C=99036 P=161697 A=45016 | A >= C and A >= P | FAIL |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20.00% and P10 below Conservative-role P10 (PO decision 7) | loss 12.80%; P10 A=-34928 C=90812 | loss <= 20.00% and A P10 < C P10 | PASS |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | 6.50% | >= 10.00% | FAIL |
| M3 | Aggressive runs with >= 1 divestiture | 71.20% | 20.00% - 50.00% | FAIL |
| M3 | Aggressive runs with >= 1 margin-call sale | 21.70% | 15.00% - 40.00% | PASS |
| M3 | Aggressive bankrupt rate | 0.20% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous) | conservative=1; political_v2=5; aggressive_v2=0 of 5 | no bot with 5 of 5 | FAIL |
| M4 | Each main bot first on >= 1 of the 5 metrics (ties count) | conservative=surv_bp; political_v2=mean,median,p10,p90,surv_bp; aggressive_v2=none | every bot >= 1 | FAIL |
| M4 | conservative top score on >= 5% of seeds (paired, ties count; PO decision 7) | 0.00% | >= 5.00% | FAIL |
| M4 | political_v2 top score on >= 5% of seeds (paired, ties count; PO decision 7) | 100.00% | >= 5.00% | PASS |
| M4 | aggressive_v2 top score on >= 5% of seeds (paired, ties count; PO decision 7) | 0.00% | >= 5.00% | FAIL |
| M5 | sentinel_a median <= 1.10 x political-role (political_v2) median | 52596 vs 138200 (100x52596=5259600, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_b median <= 1.10 x political-role (political_v2) median | 83026 vs 138200 (100x83026=8302600, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_c median <= 1.10 x political-role (political_v2) median | 82448 vs 138200 (100x82448=8244800, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_d median <= 1.10 x political-role (political_v2) median | 58125 vs 138200 (100x58125=5812500, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (political_v2) median | 128066 vs 138200 (100x128066=12806600, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (political_v2) median | 103109 vs 138200 (100x103109=10310900, 110x138200=15202000) | 100*sentinel <= 110*political | PASS |
| M6 | C1 share at Q4 (always Predatory) vs spec 8.2 32.70% | 32.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q8 (always Predatory) vs spec 8.2 38.70% | 38.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q12 (always Predatory) vs spec 8.2 41.00% | 41.12% (delta +0.12 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | Calibration integrity (deterministic: indicates a bug if violated) | seed-independent=yes; lost-control runs=0 | seed-independent and 0 lost-control runs | PASS |

Summary:
- M1: FAIL (2 of 4 sub-criteria pass)
- M2: PASS (3 of 3 sub-criteria pass)
- M3: FAIL (3 of 7 sub-criteria pass)
- M4: FAIL (1 of 5 sub-criteria pass)
- M5: PASS (6 of 6 sub-criteria pass)
- M6: PASS (4 of 4 sub-criteria pass)
