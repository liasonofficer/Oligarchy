# Plutocracy MVE Monte Carlo report

## Provenance

- seeds: 1-1000
- bots: conservative, political, aggressive, sentinel_a, sentinel_b, sentinel_c, sentinel_d, sentinel_e, sentinel_f, political_v2, political_v3, aggressive_v2, aggressive_v3, aggressive_v4, aggressive_v5
- main bots (roles safe, political, aggressive): conservative, political_v3, aggressive_v5
- knob overrides differing from defaults: reinforce_gain=10
- config: r0=100000, growth_bp=200, cash0=20000, debt0=0, influence0=10, influence_cap=100, heat0=5, ap_per_quarter=2, quarters=12, finance_action_cap=16, base_share=2000,2000,3000,3000, base_margin=2000,1500,2000,2200, defense_timer=3, c3_predatory_share_below=2500, counter_lobby_share_above=5000, weight_standard=10000, weight_predatory=13500, weight_gouge=8000, mod_predatory_bp=-800, mod_gouge_bp=1000, spill_predatory_bp=-400, spill_cap_bp=-1200, heat_predatory=3, heat_gouge=6, lambda_bp=2500, margin_min_bp=-3000, margin_max_bp=6500, smooth_new_bp=6000, smooth_prev_bp=4000, value_floor=15000, value_mult=12, senate_margin_bp=500, synergy_bp=100, conglomerate_bp=400, audit_margin_bp=-1000, minority_payout_bp=2500, seat1_mult_bp=11013, seat2_mult_bp=13400, seat2_mult_hot_bp=17000, seat3_mult_bp=9950, seat_hot_heat=50, audited_price_bp=8500, seat2_heat=15, seat2_heat_redivest=18, seat3_influence=15, ltv_bp=5982, interest_bp=400, interest_hot_bp=600, forced_sale_bp=7000, capture_cost=25,40,55, retainer=2310,3850,4620, power_cap=0,3,2, loyalty_start=70, loyalty_cap=100, loyalty_decay=10, loyalty_lose_below=50, counter_lobby_loyalty=10, recapture_cooldown=2, reinforce_cost=5000, reinforce_gain=10, audit_heat=8, audit_timer=2, quash_cost=8000, quash_heat=15,10,5, subsidy_cash=12000, subsidy_heat=15, lobby_min=1000, lobby_coef=225, lobby_hot_num=10000, lobby_hot_den=15000, pr_cost=8000, pr_base=15, pr_step=3, pr_floor=3, monopoly_floor_bp=4000, monopoly_slope=77, cooling_base=4, cooling_regulator=2, doj_start=60, doj_slope_bp=300, ag_shift=10, indict_heat=100, divest_proceeds_bp=5000, divest_heat=10, divest_lock=4, tenure_score=2000, heat_score_weight=200, calibration=0
- state_hash of the final state of the first seed (paired seeds, D10):
  - conservative seed 1: 4ac231cf51668a0dad9419cd629e9ffae36f8ca290a739dfb0518d5454cd2f78
  - political seed 1: a8c0f1dcc66af2521d250a948cc83a4c4a63db6d5adcd2e2143ded76aefe474e
  - aggressive seed 1: 0abc573253e245a1553f4b1473b9b9a25473ddec18b1209f8fc09403f422f676
  - sentinel_a seed 1: 337a0d3167556d3b76f400b81d5cdb71ed7026105aaf68a61a638aefca2dc411
  - sentinel_b seed 1: aaf35fd68037ea4237b3fca5c32a7b1df976e4e604abef7b6176531efcb1feba
  - sentinel_c seed 1: 0b54ed3c590910d727662a9bf9691e3064edafb86218aa34c3958d17a6abb6c1
  - sentinel_d seed 1: fd4dfc19211c79f8c2dd70ccbb2e65004079a2db38196065a22a5735ad7b713c
  - sentinel_e seed 1: c60b30c70d13a9d9378d6ac682fdbeca35295c72d8c409a18e7864e8f17f89da
  - sentinel_f seed 1: ce478e913504c345d20c04652c796d395d706c08bcaeddf29543f0fa3e68aa00
  - political_v2 seed 1: ed9de10c38a95c8b429dc3daf4716bc43ea6d199ec00c8938ad522c8d0a6a73c
  - political_v3 seed 1: 071b195808609dd0515c47278f4b11dc5aac10ba287eb98ad23f1838c4982237
  - aggressive_v2 seed 1: cb47ff2a0de5573d26c33ffaa134e5ce4b30dbe533ff6a81de17263e8d8b1c14
  - aggressive_v3 seed 1: cb47ff2a0de5573d26c33ffaa134e5ce4b30dbe533ff6a81de17263e8d8b1c14
  - aggressive_v4 seed 1: cd4b12e1dbef07721ed4d6e3bf7319093060e1d595799d3cf22365c4ee2365ac
  - aggressive_v5 seed 1: c1a364b61d771f264f269bd9281e2dc59609e7233661bfaa84df8dedf126ecd5

## Per-bot statistics (scores and money in $k; scores are integers; lost runs score min(0, score at loss) and are included)

| bot | n | mean | median | P10 | bottom-decile mean | P90 | max | survival | indicted | bankrupt | >=1 divest | >=1 margin sale | top-score share (paired, main 3) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| conservative | 1000 | 94409 | 95027 | 90794 | 89340 | 97080 | 99020 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% |
| political | 1000 | 86099 | 87108 | 79725 | 77246 | 90971 | 95199 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| aggressive | 1000 | 13081 | 14057 | -9170 | -11976 | 35795 | 51622 | 83.10% | 1.40% | 15.50% | 59.10% | 62.70% | - |
| sentinel_a | 1000 | 86048 | 86196 | 84237 | 83478 | 87644 | 88913 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_b | 1000 | 85509 | 86026 | 79599 | 78066 | 91979 | 95051 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_c | 1000 | 80179 | 80803 | 77256 | 76397 | 82136 | 83266 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_d | 1000 | 54148 | 54024 | 49836 | 48342 | 59157 | 62653 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_e | 1000 | 120210 | 121257 | 114516 | 112641 | 124261 | 126538 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| sentinel_f | 1000 | 122079 | 131129 | 75979 | 59960 | 150823 | 160506 | 99.70% | 0.30% | 0.00% | 51.40% | 15.20% | - |
| political_v2 | 1000 | 127398 | 128778 | 116387 | 107553 | 137175 | 146542 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | - |
| political_v3 | 1000 | 161991 | 162540 | 155922 | 153622 | 167255 | 170192 | 100.00% | 0.00% | 0.00% | 0.00% | 0.00% | 51.90% |
| aggressive_v2 | 1000 | 40625 | 39512 | 18791 | 2099 | 67952 | 75365 | 93.70% | 4.10% | 2.20% | 72.40% | 31.40% | - |
| aggressive_v3 | 1000 | 38898 | 38399 | 16769 | 1182 | 66987 | 75365 | 93.70% | 4.10% | 2.20% | 72.40% | 31.50% | - |
| aggressive_v4 | 1000 | 94376 | 98074 | 76181 | 35036 | 115412 | 167169 | 95.00% | 5.00% | 0.00% | 84.60% | 9.40% | - |
| aggressive_v5 | 1000 | 147500 | 156765 | 91364 | 55458 | 192787 | 224839 | 97.20% | 2.80% | 0.00% | 58.00% | 15.10% | 48.10% |

Top-score share: per seed, the main bot(s) with the highest score; a tie counts for every tied bot (A16), so shares can sum to more than 100%.

## Survivor-only statistics (runs that neither indicted nor went bankrupt; same D9 definitions)

| bot | survivors | survivors with score < 0 | % of survivors | survivor median | survivor P90 |
|---|---|---|---|---|---|
| conservative | 1000 | 0 | 0.00% | 95027 | 97080 |
| political | 1000 | 0 | 0.00% | 87108 | 90971 |
| aggressive | 831 | 52 | 6.25% | 17260 | 37649 |
| sentinel_a | 1000 | 0 | 0.00% | 86196 | 87644 |
| sentinel_b | 1000 | 0 | 0.00% | 86026 | 91979 |
| sentinel_c | 1000 | 0 | 0.00% | 80803 | 82136 |
| sentinel_d | 1000 | 0 | 0.00% | 54024 | 59157 |
| sentinel_e | 1000 | 0 | 0.00% | 121257 | 124261 |
| sentinel_f | 997 | 0 | 0.00% | 131188 | 150831 |
| political_v2 | 1000 | 0 | 0.00% | 128778 | 137175 |
| political_v3 | 1000 | 0 | 0.00% | 162540 | 167255 |
| aggressive_v2 | 937 | 1 | 0.10% | 40602 | 68100 |
| aggressive_v3 | 937 | 1 | 0.10% | 39512 | 67111 |
| aggressive_v4 | 950 | 0 | 0.00% | 98901 | 116165 |
| aggressive_v5 | 972 | 0 | 0.00% | 159133 | 193127 |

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
| M1 | Conservative-role P90 lowest of 3 (ties count; M1 rewritten by PO decision after the diagnosis) | C=97080 P=167255 A=192787 | C <= P and C <= A | PASS |
| M1 | Conservative-role max lowest of 3 (ties count; M1 rewritten by PO decision) | C=99020 P=170192 A=224839 | C <= P and C <= A | PASS |
| M1 | Conservative-role median between 50% and 80% of political-role median (PO decision 7) | C=95027 P=162540 (100xC=9502700, 50xP=8127000, 80xP=13003200) | 50*P <= 100*C <= 80*P (inclusive) | PASS |
| M2 | Political median highest of 3 (ties count) | C=95027 P=162540 A=156765 | P >= C and P >= A | PASS |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=155922 C=90794 | P >= C | PASS |
| M3 | Aggressive P90 > Conservative P90 (PO decision 11) | A=192787 C=97080 | A > C (strict) | PASS |
| M3 | Aggressive max highest of 3 (ties count) | C=99020 P=170192 A=224839 | A >= C and A >= P | PASS |
| M3 | Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role mean of the bottom decile < Conservative-role mean of the bottom decile (PO decision 16) | loss 2.80%; bottom-decile mean A=55458 C=89340 | loss <= 20.00% and A bottom-decile mean < C bottom-decile mean | PASS |
| INFO | Aggressive P10 vs Conservative P10 (informational, not a verdict row; superseded M3 clause) | A P10=91364 C P10=90794 | informational | INFO |
| M3 | Frozen aggressive bot loss rate (indicted + bankrupt) | 16.90% | >= 10.00% | PASS |
| M3 | Aggressive runs with >= 1 divestiture | 58.00% | >= 20.00% (no upper bound; PO decision 11) | PASS |
| M3 | Aggressive runs with >= 1 margin-call sale | 15.10% | >= 5.00% (PO decision 11) | PASS |
| M3 | Aggressive bankrupt rate | 0.00% | <= 10.00% | PASS |
| M4 | No main bot first on all of mean/median/P10/P90/max/survival (ties count; three main bots only, sentinels excluded: spec 9.4 wording ambiguous; PO decision 11) | conservative=1; political_v3=4; aggressive_v5=2 of 6 | no bot with 6 of 6 | PASS |
| M4 | Political and Aggressive roles each first on >= 1 of the 6 metrics (ties count; Conservative role exempt; PO decision 11) | conservative=surv_bp; political_v3=mean,median,p10,surv_bp; aggressive_v5=p90,max | political and aggressive roles >= 1 | PASS |
| M4 | political_v3 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 51.90% | >= 5.00% | PASS |
| M4 | aggressive_v5 top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt) | 48.10% | >= 5.00% | PASS |
| M5 | sentinel_a median <= 1.10 x political-role (political_v3) median | 86196 vs 162540 (100x86196=8619600, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_b median <= 1.10 x political-role (political_v3) median | 86026 vs 162540 (100x86026=8602600, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_c median <= 1.10 x political-role (political_v3) median | 80803 vs 162540 (100x80803=8080300, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_d median <= 1.10 x political-role (political_v3) median | 54024 vs 162540 (100x54024=5402400, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_e median <= 1.10 x political-role (political_v3) median | 121257 vs 162540 (100x121257=12125700, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
| M5 | sentinel_f median <= 1.10 x political-role (political_v3) median | 131129 vs 162540 (100x131129=13112900, 110x162540=17879400) | 100*sentinel <= 110*political | PASS |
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
