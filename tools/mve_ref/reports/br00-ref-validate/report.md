# Plutocracy MVE Monte Carlo report

## Provenance

- seeds: 1001-1500
- bots: conservative, political, aggressive, sentinel_a, sentinel_b, sentinel_c, sentinel_d, sentinel_e, sentinel_f, political_v2, political_v3, aggressive_v2, aggressive_v3, aggressive_v4, aggressive_v5
- main bots (roles safe, political, aggressive): conservative, political_v3, aggressive_v5
- knob overrides differing from defaults: none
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
| conservative | 500 | 94281 | 94767 | 90725 | 89724 | 96859 | 98321 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| political | 500 | 85851 | 86578 | 79400 | 77373 | 90637 | 94357 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| aggressive | 500 | 12320 | 12699 | -9528 | -11692 | 31648 | 51817 | 84.20% | 0.80% | 15.00% | 54.60% | 68.20% | - |
| sentinel_a | 500 | 85973 | 86139 | 83936 | 83301 | 87653 | 88660 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_b | 500 | 85235 | 85632 | 79440 | 77951 | 91922 | 95014 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_c | 500 | 80075 | 80628 | 77207 | 76442 | 82110 | 82997 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_d | 500 | 53993 | 53884 | 49844 | 48608 | 58593 | 62536 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_e | 500 | 120036 | 120868 | 114350 | 112523 | 124204 | 125942 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_f | 500 | 123597 | 131716 | 77189 | 60309 | 151907 | 158887 | 99.40% | 0.60% | 0.00% | 48.80% | 13.20% | - |
| political_v2 | 500 | 127393 | 128845 | 116192 | 108159 | 137092 | 144903 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| political_v3 | 500 | 161612 | 161955 | 155903 | 153634 | 167013 | 170229 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 52.80% |
| aggressive_v2 | 500 | 40797 | 39999 | 17530 | 3279 | 67269 | 73326 | 93.60% | 5.80% | 0.60% | 66.80% | 34.80% | - |
| aggressive_v3 | 500 | 38959 | 38505 | 13878 | 2251 | 66850 | 73326 | 93.60% | 5.80% | 0.60% | 66.80% | 35.00% | - |
| aggressive_v4 | 500 | 95575 | 97654 | 79676 | 41988 | 118038 | 171120 | 95.80% | 4.20% | 0.00% | 87.80% | 6.40% | - |
| aggressive_v5 | 500 | 147559 | 153892 | 90160 | 60716 | 194388 | 219319 | 98.00% | 2.00% | 0.00% | 56.60% | 14.40% | 47.20% |

Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every tied bot (A16), so shares can sum to more than 100%.

## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)

| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |
|---|---|---|---|---|---|
| conservative | 500 | 0 | 0.00% | 94767 | 96859 |
| political | 500 | 0 | 0.00% | 86578 | 90637 |
| aggressive | 421 | 31 | 7.36% | 16586 | 34591 |
| sentinel_a | 500 | 0 | 0.00% | 86139 | 87653 |
| sentinel_b | 500 | 0 | 0.00% | 85632 | 91922 |
| sentinel_c | 500 | 0 | 0.00% | 80628 | 82110 |
| sentinel_d | 500 | 0 | 0.00% | 53884 | 58593 |
| sentinel_e | 500 | 0 | 0.00% | 120868 | 124204 |
| sentinel_f | 497 | 0 | 0.00% | 132072 | 152078 |
| political_v2 | 500 | 0 | 0.00% | 128845 | 137092 |
| political_v3 | 500 | 0 | 0.00% | 161955 | 167013 |
| aggressive_v2 | 468 | 0 | 0.00% | 41556 | 67868 |
| aggressive_v3 | 468 | 1 | 0.21% | 39688 | 67038 |
| aggressive_v4 | 479 | 0 | 0.00% | 98280 | 119606 |
| aggressive_v5 | 490 | 0 | 0.00% | 154975 | 194700 |

Note: lost runs (indicted or bankrupt) score min(0, S), where S is the normal score formula on the state at the moment of loss (product-owner decision replacing spec 6.11's 'lost run = 0'), so a loss never outscores the same position kept alive. The survivor-only columns show survivors separately.

## M6 calibration (C1 always Predatory, events and AI reactions off)

| quarter | C1 share mean | min | max | seeds |
|---|---|---|---|---|
| Q1 | 23.93% | 23.93% | 23.93% | 500 |
| Q2 | 27.38% | 27.38% | 27.38% | 500 |
| Q3 | 30.32% | 30.32% | 30.32% | 500 |
| Q4 | 32.78% | 32.78% | 32.78% | 500 |
| Q5 | 34.80% | 34.80% | 34.80% | 500 |
| Q6 | 36.43% | 36.43% | 36.43% | 500 |
| Q7 | 37.74% | 37.74% | 37.74% | 500 |
| Q8 | 38.78% | 38.78% | 38.78% | 500 |
| Q9 | 39.60% | 39.60% | 39.60% | 500 |
| Q10 | 40.24% | 40.24% | 40.24% | 500 |
| Q11 | 40.73% | 40.73% | 40.73% | 500 |
| Q12 | 41.12% | 41.12% | 41.12% | 500 |

Seed-independent (min == max at every quarter): yes
Runs that lost C1 control (divestiture or margin sale) before the end: 0 of 500
Runs that ended early (indicted or bankrupt): 0 of 500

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
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=96859 P=167013 A=194388 | C <= P and C <= A | PASS |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=98321 P=170229 A=219319 | C <= P and C <= A | PASS |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=94767 P=161955 (100xC=9476700, 50xP=8097750, 80xP=12956400) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=94767 P=161955 A=153892 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=155903 C=90725 | P >= C | PASS |
| M3 | Aggressive P90 > Conservative P90 (PO decision 11) | A=194388 C=96859 | A > C (strict) | PASS |
| M3 | Aggressive max highest of 3 (ties count) | C=98321 P=170229 A=219319 | A >= C and A >= P | PASS |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile < Conservative-role mean of the bottom decile (PO decision 16) | loss 2.00%; bottom-decile mean A=60716 C=89724 | loss <= 20.00% and A bottom-decile mean < C bottom-decile mean | PASS |
| INFO | Aggressive P10 vs Conservative P10 (informational, not a verdict row; superseded M3 clause) | A P10=90160 C P10=90725 | informational | INFO |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | 15.80% | >= 10.00% | PASS |
| M3 | Aggressive runs with >= 1 divestiture | 56.60% | >= 20.00% (no upper bound; PO decision 11) | PASS |
| M3 | Aggressive runs with >= 1 margin-call sale | 14.40% | >= 5.00% (PO decision 11) | PASS |
| M3 | Aggressive bankrupt rate | 0.00% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/max/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11) | conservative=1; political_v3=4; aggressive_v5=2 of 6 | no bot with 6 of 6 | PASS |
| M4 | Political and Aggressive roles each first on >= 1 of the 6 metrics (ties count; Conservative role exempt; PO decision 11) | conservative=surv_bp; political_v3=mean,median,p10,surv_bp; aggressive_v5=p90,max | political and aggressive roles >= 1 | PASS |
| M4 | political_v3 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 52.80% | >= 5.00% | PASS |
| M4 | aggressive_v5 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 47.20% | >= 5.00% | PASS |
| M5 | sentinel_a median <= 1.10 x political-role (political_v3) median | 86139 vs 161955 (100x86139=8613900, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_b median <= 1.10 x political-role (political_v3) median | 85632 vs 161955 (100x85632=8563200, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_c median <= 1.10 x political-role (political_v3) median | 80628 vs 161955 (100x80628=8062800, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_d median <= 1.10 x political-role (political_v3) median | 53884 vs 161955 (100x53884=5388400, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (political_v3) median | 120868 vs 161955 (100x120868=12086800, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (political_v3) median | 131716 vs 161955 (100x131716=13171600, 110x161955=17815050) | 100*sentinel <= 110*political | PASS |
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
