# Plutocracy MVE Monte Carlo report

## Provenance

- seeds: 1-1000
- bots: conservative, political, aggressive, sentinel_a, sentinel_b, sentinel_c, sentinel_d
- knob overrides differing from defaults: heat_score_weight=0
- config: r0=100000, growth_bp=200, cash0=20000, debt0=0, influence0=10, influence_cap=100, heat0=5, ap_per_quarter=2, quarters=12, finance_action_cap=16, base_share=2000,2000,3000,3000, base_margin=2000,1500,2000,2200, defense_timer=3, c3_predatory_share_below=2500, counter_lobby_share_above=5000, weight_standard=10000, weight_predatory=13500, weight_gouge=8000, mod_predatory_bp=-800, mod_gouge_bp=1000, spill_predatory_bp=-400, spill_cap_bp=-1200, heat_predatory=3, heat_gouge=6, lambda_bp=2500, margin_min_bp=-3000, margin_max_bp=6500, smooth_new_bp=6000, smooth_prev_bp=4000, value_floor=15000, value_mult=12, senate_margin_bp=500, synergy_bp=200, audit_margin_bp=-1000, minority_payout_bp=2500, seat1_mult_bp=11000, seat2_mult_bp=14000, seat2_mult_hot_bp=17000, seat3_mult_bp=10000, seat_hot_heat=50, audited_price_bp=8500, seat2_heat=12, seat2_heat_redivest=18, seat3_influence=15, ltv_bp=5000, interest_bp=400, interest_hot_bp=600, forced_sale_bp=7000, capture_cost=25,40,55, retainer=1500,2500,3000, power_cap=0,3,2, loyalty_start=70, loyalty_cap=100, loyalty_decay=10, loyalty_lose_below=50, counter_lobby_loyalty=10, recapture_cooldown=2, reinforce_cost=5000, reinforce_gain=25, audit_heat=8, audit_timer=2, quash_cost=8000, quash_heat=15,10,5, subsidy_cash=12000, subsidy_heat=15, lobby_min=1000, lobby_coef=225, lobby_hot_num=10000, lobby_hot_den=15000, pr_cost=8000, pr_base=15, pr_step=3, pr_floor=3, monopoly_floor_bp=4000, monopoly_slope=50, cooling_base=3, cooling_regulator=2, doj_start=60, doj_slope_bp=200, ag_shift=10, indict_heat=100, divest_proceeds_bp=5000, divest_heat=10, divest_lock=4, tenure_score=2000, heat_score_weight=0, calibration=0
- state_hash of the final state of the first seed (paired seeds, D10):
  - conservative seed 1: f8fa67dd61d7eac398d9b8c82646cbe0324bf2a7e888222683d1f01e13edfeb9
  - political seed 1: 3094843488363c1ffbd01551926882c63897486c9f30d0eaf189e5b32677417e
  - aggressive seed 1: 6efe8e6c84fa24bf4b30736e3e736aaefa1a4469783d19087b48e66e94c3f2e3
  - sentinel_a seed 1: 81f3820d0121863033049f588446e2764783a541142d1723bb7a8798486ce2d2
  - sentinel_b seed 1: ddf19544d5d10572f4e4b8756d0c39f1f5e6bfcbc4da0890eeb8ebb7f65388c2
  - sentinel_c seed 1: 3d3d7eb12b93f542836e680ef6e8d04cc753c83c6b345401f2be52f5129bf6df
  - sentinel_d seed 1: 2d717c89b974faddcf8e0b356ed2bc2250e17eb2eae29e3a1881056e65b9172a

## Per-bot statistics (scores and money in $k; scores are integers; lost runs score 0 and are included)

| bot | n | mean | median | P10 | P90 | max | survival | indicted | bankrupt | >=1 divest | >=1 margin sale | top-score share (paired, main 3) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| conservative | 1000 | 94427 | 95043 | 90812 | 97113 | 99036 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 28.00% |
| political | 1000 | 96072 | 96832 | 89759 | 101490 | 106144 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 72.00% |
| aggressive | 1000 | 30208 | 30102 | 8032 | 50641 | 70636 | 93.50% | 6.10% | 0.40% | 74.30% | 37.50% | 0.00% |
| sentinel_a | 1000 | 91448 | 91596 | 89637 | 93044 | 94313 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_b | 1000 | 85509 | 86026 | 79599 | 91979 | 95051 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_c | 1000 | 81842 | 82448 | 78942 | 83792 | 84943 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_d | 1000 | 58901 | 58677 | 53887 | 64152 | 71245 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |

Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every tied bot (A16), so shares can sum to more than 100%.

## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)

| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |
|---|---|---|---|---|---|
| conservative | 1000 | 0 | 0.00% | 95043 | 97113 |
| political | 1000 | 0 | 0.00% | 96832 | 101490 |
| aggressive | 935 | 0 | 0.00% | 31150 | 51596 |
| sentinel_a | 1000 | 0 | 0.00% | 91596 | 93044 |
| sentinel_b | 1000 | 0 | 0.00% | 86026 | 91979 |
| sentinel_c | 1000 | 0 | 0.00% | 82448 | 83792 |
| sentinel_d | 1000 | 0 | 0.00% | 58677 | 64152 |

Note: lost runs (indicted or bankrupt) score 0 per spec 6.11, so a lost run can outscore a surviving run with a negative score (spec open question 2). Scoring is unchanged; the survivor-only columns show the effect.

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
| M1 | Conservative median | 95043 | >= 52000 (52000 is start net worth; the Q0 score would be 47000, A17) | PASS |
| M1 | Conservative mean lowest of 3 (ties count) | C=94427 P=96072 A=30208 | C <= P and C <= A | FAIL |
| M2 | Political median highest of 3 (ties count) | C=95043 P=96832 A=30102 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=89759 C=90812 | P >= C | FAIL |
| M3 | Aggressive P90 highest of 3 (ties count) | C=97113 P=101490 A=50641 | A >= C and A >= P | FAIL |
| M3 | Aggressive max highest of 3 (ties count) | C=99036 P=106144 A=70636 | A >= C and A >= P | FAIL |
| M3 | Aggressive indicted rate | 6.10% | 10.00% - 30.00% | FAIL |
| M3 | Aggressive runs with >= 1 divestiture | 74.30% | 20.00% - 50.00% | FAIL |
| M3 | Aggressive runs with >= 1 margin-call sale | 37.50% | 15.00% - 40.00% | PASS |
| M3 | Aggressive bankrupt rate | 0.40% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous) | conservative=2; political=4; aggressive=0 of 5 | no bot with 5 of 5 | PASS |
| M4 | Each main bot first on >= 1 of the 5 metrics (ties count) | conservative=p10,surv_bp; political=mean,median,p90,surv_bp; aggressive=none | every bot >= 1 | FAIL |
| M4 | conservative top score on >= 10% of seeds (paired, ties count) | 28.00% | >= 10.00% | PASS |
| M4 | political top score on >= 10% of seeds (paired, ties count) | 72.00% | >= 10.00% | PASS |
| M4 | aggressive top score on >= 10% of seeds (paired, ties count) | 0.00% | >= 10.00% | FAIL |
| M5 | sentinel_a median <= 1.10 x Political median | 91596 vs 96832 (100x91596=9159600, 110x96832=10651520) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_b median <= 1.10 x Political median | 86026 vs 96832 (100x86026=8602600, 110x96832=10651520) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_c median <= 1.10 x Political median | 82448 vs 96832 (100x82448=8244800, 110x96832=10651520) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_d median <= 1.10 x Political median | 58677 vs 96832 (100x58677=5867700, 110x96832=10651520) | 100*sentinel <= 110*political | PASS |
| M6 | C1 share at Q4 (always Predatory) vs spec 8.2 32.70% | 32.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q8 (always Predatory) vs spec 8.2 38.70% | 38.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q12 (always Predatory) vs spec 8.2 41.00% | 41.12% (delta +0.12 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | Calibration integrity (deterministic: indicates a bug if violated) | seed-independent=yes; lost-control runs=0 | seed-independent and 0 lost-control runs | PASS |

Summary:
- M1: FAIL (2 of 3 sub-criteria pass)
- M2: FAIL (2 of 3 sub-criteria pass)
- M3: FAIL (2 of 6 sub-criteria pass)
- M4: FAIL (3 of 5 sub-criteria pass)
- M5: PASS (4 of 4 sub-criteria pass)
- M6: PASS (4 of 4 sub-criteria pass)
