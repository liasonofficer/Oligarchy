# Plutocracy MVE Monte Carlo report

## Provenance

- seeds: 1001-2000
- bots: conservative, political, aggressive, sentinel_a, sentinel_b, sentinel_c, sentinel_d, sentinel_e, sentinel_f, political_v2, political_v3, aggressive_v2, aggressive_v3, aggressive_v4, aggressive_v5
- main bots (roles safe, political, aggressive): conservative, political_v3, aggressive_v5
- knob overrides differing from defaults: reinforce_gain=10
- config: r0=100000, growth_bp=200, cash0=20000, debt0=0, influence0=10, influence_cap=100, heat0=5, ap_per_quarter=2, quarters=12, finance_action_cap=16, base_share=2000,2000,3000,3000, base_margin=2000,1500,2000,2200, defense_timer=3, c3_predatory_share_below=2500, counter_lobby_share_above=5000, weight_standard=10000, weight_predatory=13500, weight_gouge=8000, mod_predatory_bp=-800, mod_gouge_bp=1000, spill_predatory_bp=-400, spill_cap_bp=-1200, heat_predatory=3, heat_gouge=6, lambda_bp=2500, margin_min_bp=-3000, margin_max_bp=6500, smooth_new_bp=6000, smooth_prev_bp=4000, value_floor=15000, value_mult=12, senate_margin_bp=500, synergy_bp=100, conglomerate_bp=400, audit_margin_bp=-1000, minority_payout_bp=2500, seat1_mult_bp=11013, seat2_mult_bp=13400, seat2_mult_hot_bp=17000, seat3_mult_bp=9950, seat_hot_heat=50, audited_price_bp=8500, seat2_heat=15, seat2_heat_redivest=18, seat3_influence=15, ltv_bp=5982, interest_bp=400, interest_hot_bp=600, forced_sale_bp=7000, capture_cost=25,40,55, retainer=2310,3850,4620, power_cap=0,3,2, loyalty_start=70, loyalty_cap=100, loyalty_decay=10, loyalty_lose_below=50, counter_lobby_loyalty=10, recapture_cooldown=2, reinforce_cost=5000, reinforce_gain=10, audit_heat=8, audit_timer=2, quash_cost=8000, quash_heat=15,10,5, subsidy_cash=12000, subsidy_heat=15, lobby_min=1000, lobby_coef=225, lobby_hot_num=10000, lobby_hot_den=15000, pr_cost=8000, pr_base=15, pr_step=3, pr_floor=3, monopoly_floor_bp=4000, monopoly_slope=77, cooling_base=4, cooling_regulator=2, doj_start=60, doj_slope_bp=300, ag_shift=10, indict_heat=100, divest_proceeds_bp=5000, divest_heat=10, divest_lock=4, tenure_score=2000, heat_score_weight=200, calibration=0
- state_hash of the final state of the first seed (paired seeds, D10):
  - conservative seed 1001: ca7130958707127024a067089c2fff82cb26254b4217339de000dab6053ab473
  - political seed 1001: 2f17c8bd965558e735272d40dd3514531b64973998e9ba9750f64cb1f993ab4f
  - aggressive seed 1001: 41207953d62902cd266217a6787774e6f629622116b363b795d026d01dfa2e9f
  - sentinel_a seed 1001: f4103a81c0b07ff7a06eb75c414dd95d21e283524c20537fe938559b9e3de968
  - sentinel_b seed 1001: f13637cba3104bd2fac9f12d4953d1814871648fd2a36b6e15824ca83014e23d
  - sentinel_c seed 1001: 5a4c29ff5f1eb1c33c72de06dbe78d50da44ec6b6e84205f3c42c887af35468a
  - sentinel_d seed 1001: 0862c737e4f79d47a1fb3ea2b9c4adcf9d1a22f1b4b924232a1ae58df692da13
  - sentinel_e seed 1001: a59322bc63fe981baa50b1b9e78d98ade4738741e0c7661a3f85476e46de4772
  - sentinel_f seed 1001: 9fb4ad1a8dcc20a6703967c9d8168c8d4441d4cb5e2ba5cabd601b99d8fb2c60
  - political_v2 seed 1001: 99184222b96b4211c23af4598a48a836d7f73e464cf55c56d18637e0e2da5534
  - political_v3 seed 1001: 332a67aa92a1cea6326f2a36946a5abb116977d05983ddd933da3c22b511f7cc
  - aggressive_v2 seed 1001: 139e45f9529946584c38e640d2ea8ff68a2d00b7b9d4b4a220a1530a36bc8e6a
  - aggressive_v3 seed 1001: 139e45f9529946584c38e640d2ea8ff68a2d00b7b9d4b4a220a1530a36bc8e6a
  - aggressive_v4 seed 1001: 54cec2ecf810b142752b9892f9f2ebca0b1cc90de06b87e2cc4a81730efeb908
  - aggressive_v5 seed 1001: f4355442c87b69d8e37c5cce6fed1d352470a9d4c5dbbfba6a181ca8283e74d9

## Per-bot statistics (scores and money in $k; scores are integers; lost runs score min(0, score at loss) and are included)

| bot | n | mean | median | P10 | bottom-decile mean | P90 | max | survival | indicted | bankrupt | >=1 divest | >=1 margin sale | top-score share (paired, main 3) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| conservative | 1000 | 94285 | 94847 | 90549 | 89439 | 97026 | 98714 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| political | 1000 | 85808 | 86578 | 79134 | 77079 | 90696 | 95199 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| aggressive | 1000 | 12088 | 13220 | -9528 | -11744 | 31107 | 57044 | 82.80% | 1.00% | 16.20% | 55.00% | 69.20% | - |
| sentinel_a | 1000 | 85989 | 86162 | 84052 | 83327 | 87604 | 88660 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_b | 1000 | 85381 | 85797 | 79483 | 77949 | 92095 | 95014 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_c | 1000 | 80083 | 80689 | 77180 | 76343 | 82131 | 83050 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_d | 1000 | 54031 | 54023 | 49785 | 48585 | 58680 | 62653 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_e | 1000 | 120057 | 120984 | 114271 | 112463 | 124232 | 126282 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_f | 1000 | 123772 | 131493 | 79374 | 63631 | 151240 | 162871 | 99.60% | 0.40% | 0.00% | 51.50% | 12.60% | - |
| political_v2 | 1000 | 127182 | 128654 | 116252 | 106114 | 136994 | 146035 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| political_v3 | 1000 | 161720 | 162267 | 155800 | 153569 | 167007 | 170273 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 51.60% |
| aggressive_v2 | 1000 | 41173 | 40170 | 18596 | 3539 | 68095 | 73326 | 94.20% | 4.70% | 1.10% | 68.00% | 35.40% | - |
| aggressive_v3 | 1000 | 39416 | 38964 | 15914 | 2604 | 67247 | 73326 | 94.20% | 4.70% | 1.10% | 68.00% | 35.60% | - |
| aggressive_v4 | 1000 | 96426 | 98241 | 79118 | 45610 | 119078 | 171120 | 96.40% | 3.60% | 0.00% | 89.10% | 6.10% | - |
| aggressive_v5 | 1000 | 148504 | 155531 | 90907 | 59493 | 194563 | 220877 | 97.70% | 2.30% | 0.00% | 57.00% | 14.10% | 48.40% |

Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every tied bot (A16), so shares can sum to more than 100%.

## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)

| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |
|---|---|---|---|---|---|
| conservative | 1000 | 0 | 0.00% | 94847 | 97026 |
| political | 1000 | 0 | 0.00% | 86578 | 90696 |
| aggressive | 828 | 54 | 6.52% | 16416 | 33622 |
| sentinel_a | 1000 | 0 | 0.00% | 86162 | 87604 |
| sentinel_b | 1000 | 0 | 0.00% | 85797 | 92095 |
| sentinel_c | 1000 | 0 | 0.00% | 80689 | 82131 |
| sentinel_d | 1000 | 0 | 0.00% | 54023 | 58680 |
| sentinel_e | 1000 | 0 | 0.00% | 120984 | 124232 |
| sentinel_f | 996 | 0 | 0.00% | 131571 | 151270 |
| political_v2 | 1000 | 0 | 0.00% | 128654 | 136994 |
| political_v3 | 1000 | 0 | 0.00% | 162267 | 167007 |
| aggressive_v2 | 942 | 0 | 0.00% | 41554 | 68308 |
| aggressive_v3 | 942 | 1 | 0.10% | 39812 | 67421 |
| aggressive_v4 | 964 | 0 | 0.00% | 98782 | 119606 |
| aggressive_v5 | 977 | 0 | 0.00% | 157624 | 194728 |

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
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=97026 P=167007 A=194563 | C <= P and C <= A | PASS |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=98714 P=170273 A=220877 | C <= P and C <= A | PASS |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=94847 P=162267 (100xC=9484700, 50xP=8113350, 80xP=12981360) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=94847 P=162267 A=155531 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=155800 C=90549 | P >= C | PASS |
| M3 | Aggressive P90 > Conservative P90 (PO decision 11) | A=194563 C=97026 | A > C (strict) | PASS |
| M3 | Aggressive max highest of 3 (ties count) | C=98714 P=170273 A=220877 | A >= C and A >= P | PASS |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile < Conservative-role mean of the bottom decile (PO decision 16) | loss 2.30%; bottom-decile mean A=59493 C=89439 | loss <= 20.00% and A bottom-decile mean < C bottom-decile mean | PASS |
| INFO | Aggressive P10 vs Conservative P10 (informational, not a verdict row; superseded M3 clause) | A P10=90907 C P10=90549 | informational | INFO |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | 17.20% | >= 10.00% | PASS |
| M3 | Aggressive runs with >= 1 divestiture | 57.00% | >= 20.00% (no upper bound; PO decision 11) | PASS |
| M3 | Aggressive runs with >= 1 margin-call sale | 14.10% | >= 5.00% (PO decision 11) | PASS |
| M3 | Aggressive bankrupt rate | 0.00% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/max/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11) | conservative=1; political_v3=4; aggressive_v5=2 of 6 | no bot with 6 of 6 | PASS |
| M4 | Political and Aggressive roles each first on >= 1 of the 6 metrics (ties count; Conservative role exempt; PO decision 11) | conservative=surv_bp; political_v3=mean,median,p10,surv_bp; aggressive_v5=p90,max | political and aggressive roles >= 1 | PASS |
| M4 | political_v3 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 51.60% | >= 5.00% | PASS |
| M4 | aggressive_v5 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 48.40% | >= 5.00% | PASS |
| M5 | sentinel_a median <= 1.10 x political-role (political_v3) median | 86162 vs 162267 (100x86162=8616200, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_b median <= 1.10 x political-role (political_v3) median | 85797 vs 162267 (100x85797=8579700, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_c median <= 1.10 x political-role (political_v3) median | 80689 vs 162267 (100x80689=8068900, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_d median <= 1.10 x political-role (political_v3) median | 54023 vs 162267 (100x54023=5402300, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (political_v3) median | 120984 vs 162267 (100x120984=12098400, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (political_v3) median | 131493 vs 162267 (100x131493=13149300, 110x162267=17849370) | 100*sentinel <= 110*political | PASS |
| M6 | C1 share at Q4 (always Predatory) vs spec 8.2 32.70% | 32.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q8 (always Predatory) vs spec 8.2 38.70% | 38.78% (delta +0.08 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | C1 share at Q12 (always Predatory) vs spec 8.2 41.00% | 41.12% (delta +0.12 pp) | abs(delta) <= 1.00 pp | PASS |
| M6 | Calibration integrity (deterministic: indicates a bug if violated) | seed-independent=yes; lost-control runs=0 | seed-independent and 0 lost-control runs | PASS |

Summary:
- M1: PASS (4 of 4 sub-criteria pass)
- M2: PASS (3 of 3 sub-criteria pass)
- M3: PASS (7 of 7 sub-criteria pass)
- M4: PASS (4 of 4 sub-criteria pass)
- M5: PASS (6 of 6 sub-criteria pass)
- M6: PASS (4 of 4 sub-criteria pass)
