# Tuning log (plan section 5; D11)

Tuning changes are recorded here, not in the spec. The owner folds accepted changes into the spec.

## Protocol
1. One knob per round, changed via `--knob name=value` (defaults in `config.py` are not touched).
2. Rerun the same seeds 1..1000 with all bots:
   `/usr/local/bin/python3 tools/mve_ref/montecarlo.py --seeds 1-1000 --bots all --knob NAME=VALUE --out tools/mve_ref/reports/rNN-NAME`
3. Append an entry: round number, knob, old -> new, hypothesis (which failing target and why, citing spec
   section 10 risks), report path, M1-M6 verdict diff versus the previous best round, keep/revert.
4. Keep a change only if it fixes its target without breaking a target that passed before. Otherwise revert.
5. First knobs follow spec section 10: Political slowness first (retainers, then synergy). For Aggressive
   runaway P90, LTV/interest before the multiple.
6. M6 is a correctness check, not a tuning target. Never tune lambda to fit it.
7. The product owner approves the final knob set; defaults, pinned tests and golden files are then updated together.
8. Stop conditions: plan section 7 (for example 6 rounds without M1-M5 all passing).

Reports are deterministic (no timestamps or paths): a rerun with the same inputs is byte-identical.

## Round 0 baseline
- Change: none (all defaults; `--knob lambda_bp=2500` reproduces it byte for byte).
- Report: `tools/mve_ref/reports/r00-baseline/report.md` and `report.json`.
- Provenance: seeds 1-1000 (paired, same seed for every bot), all 7 bots, default `Config` (full dump in the report),
  engine M1-M4 as Gate-A reviewed. The state_hash of each bot's seed-1 final state is in the report header.
- Verdicts exactly as produced (M1-M5 are FAIL as measured; nothing was adjusted):

| id | check | measured | threshold | result |
|---|---|---|---|---|
| M1 | Conservative survival | 100.00% | >= 98.00% | PASS |
| M1 | Conservative median | 95043 | >= 52000 | PASS |
| M1 | Conservative mean lowest of 3 | C=94427 P=72099 A=-24232 | C lowest | FAIL |
| M2 | Political median highest of 3 | C=95043 P=72159 A=-24573 | P highest | FAIL |
| M2 | Political survival | 100.00% | >= 90.00% | PASS |
| M2 | Political P10 vs Conservative P10 | P=60968 C=90812 | P >= C | FAIL |
| M3 | Aggressive P90 highest of 3 | C=97113 P=82990 A=0 | A highest | FAIL |
| M3 | Aggressive max highest of 3 | C=99036 P=91667 A=21837 | A highest | FAIL |
| M3 | Aggressive indicted rate | 6.10% | 10-30% | FAIL |
| M3 | Aggressive runs with >= 1 divestiture | 74.30% | 20-50% | FAIL |
| M3 | Aggressive runs with >= 1 margin-call sale | 37.50% | 15-40% | PASS |
| M3 | Aggressive bankrupt rate | 0.40% | <= 10% | PASS |
| M4 | No main bot first on all 5 metrics | conservative=5 of 5 | none with 5 | FAIL |
| M4 | Each main bot first on >= 1 metric | aggressive=none | all >= 1 | FAIL |
| M4 | conservative / political / aggressive top-score share | 100.00% / 0.00% / 0.00% | >= 10% each | PASS / FAIL / FAIL |
| M5 | sentinel_a / b / c / d median <= 1.10 x Political | 52596 / 83026 / 82448 / 58125 vs 72159 | 100s <= 110p | PASS / FAIL / FAIL / PASS |
| M6 | C1 share Q4 / Q8 / Q12 vs 32.7 / 38.7 / 41.0% | 32.78 / 38.78 / 41.12% (+0.08 / +0.08 / +0.12 pp) | abs delta <= 1.00 pp | PASS / PASS / PASS |

Per milestone: M1 FAIL (2/3), M2 FAIL (1/3), M3 FAIL (2/6), M4 FAIL (1/5), M5 FAIL (2/4), M6 PASS (3/3).

Observations to carry into tuning (measured, not yet acted on):
- Conservative scores about 95000 and outscores everything except sentinels b and c; Aggressive has a negative
  median (-24573) with 74.30% of runs divesting.
- Political (200 sample seeds, bot only): captures Regulator and AG in every run, never Senate (0 of 200), Quash and
  Subsidy are never used (0 uses). Heat never reaches 55 and Senate (55 Influence) is out of reach in 12 quarters.
  Sentinel_d likewise: AG in 200 of 200, Senate 0, Subsidy 0, Quash 68 uses in total.
- These bot behaviours are reported, not patched (bots.py is outside this milestone).

## Gate B review fixes (harness only; no engine change)
- Round 0 report re-rendered with Gate B additions; numbers unchanged. Changed/added lines versus the previous
  r00-baseline: stats heading gained the units label ($k); new survivor-only statistics section and the 6.11
  note; "M6 targets used" line (recomputed from lambda_bp and base_share[0], 3270/3870/4100 at defaults);
  M1 median threshold text (A17: 52000 is net worth, Q0 score 47000); M4 row text (main bots only, sentinels
  excluded); new M6 row "Calibration integrity" (seed-independent, 0 lost-control runs), which moves the M6
  summary line from "3 of 3" to "4 of 4". Every M1-M6 verdict result and every number is identical.
- Harness: knobs whitelisted to spec 9.4 (+ interest_bp, interest_hot_bp from spec 10 risk 3) with range checks;
  `--allow-nonlist` admits others and prints NON-LIST KNOB in the report header; duplicate seeds rejected;
  rate bounds decided on counts (count*10000 vs bound*n).
- Observation: with `--knob lambda_bp=1000 --seeds 1-50` the three M6 share rows pass against the recomputed
  targets, but 8 calibration runs lose C1 control, so the integrity row (and M6) FAILs; investigate before
  trusting calibration at low lambda.

## X1/X3 diagnostics (not a tuning round; no default changed)
- X1 (heat_score_weight=0, 1000 seeds, report reports/x01-heatw0): medians conservative 95043, political 96832,
  aggressive 30102, sentinel_a 91596, sentinel_b 86026, sentinel_c 82448, sentinel_d 58677.
- X3 (reports/x03-bots, seeds 1-1000; DIAGNOSTIC bots added to the registry, selected by explicit name only,
  `--bots all` is still exactly the original seven and r00-baseline regenerates byte-identical):
  sentinel_e median 128066 (mean 127018, no divest, no margin sale, 100% survival); political_noaudit median 96223
  vs political 72159; aggressive_lean median 0 (mean 1473, survivor median -1436, indicted 12.60%) vs aggressive -24573.
- Notes: sentinel_e takes C2 by end of Q1 in 18 of seeds 1-20 (seed 8 completes seat 2 in Q2: Political's own
  borrow rule only fits seat 1 under D_max in Q1). aggressive_lean: "surplus" means cash above 3000 plus the cost of
  the pending seat purchase; no seat of any kind after Q8.

## x04: v2 bots (DIAGNOSTIC; not a tuning round, does not count toward the round limit)
- PO decisions applied in the harness: M1 rewritten (Conservative-role survival >= 98%; lowest P90 and lowest max of the
  three main bots, ties count; median >= 85% of the political-role median, 100*C >= 85*P; the old 'median >= 52000'
  and 'lowest mean' rows and the A17 note are removed). Archived reports/r00-baseline was produced under the OLD M1
  rules and is not regenerated; regenerating it with the new rules is expected to change only the M1 rows.
- Harness: `--bots full` = original seven + sentinel_e + political_v2 + aggressive_v2 (`all` unchanged);
  `--main A,B,C` (default conservative,political,aggressive; roles safe, political, aggressive; header prints them);
  M5 covers every sentinel_a..e present in the run set.
- Bots: `political_v2` (no audit; Regulator then Senate, AG only at Heat >= 55; two lobbies per quarter once C2 is
  controlled) and `aggressive_v2` (same functions as aggressive_lean). r00 bots frozen (seed-1 state hashes pinned in tests).
- Run: `--seeds 1-1000 --bots full --main conservative,political_v2,aggressive_v2` -> reports/x04-v2bots.
  Medians: conservative 95043, political_v2 138200, aggressive_v2 -4792, sentinel_e 128066. Verdicts: M1 FAIL (1/4),
  M2 PASS, M3 FAIL (3/6), M4 FAIL (1/5), M5 PASS (5/5, sentinel_e 128066 vs 110% x 138200), M6 PASS.

## r01 re-baseline (not a tuning round): new lost-run scoring + rewritten M1 + v2 bots
- Changes since r00 (PO decisions, see docs/plutocracy-engine-plan.md section 8): lost run scores min(0, S at loss); M1 rewritten (survival >= 98%, lowest P90 and max, median >= 85% of Political-role median); `political_v2`, `aggressive_v2`, `sentinel_e` added; `--bots full`, `--main` added. Engine rules otherwise unchanged; frozen r00 bots unchanged in behaviour.
- `reports/r01-frozen` (`--bots all`, original trio as main): M1 FAIL (2/4), M2 FAIL (1/3), M3 FAIL (2/6), M4 FAIL (1/5), M5 FAIL (2/4), M6 PASS (4/4).
- `reports/r01-v2main` (`--bots full --main conservative,political_v2,aggressive_v2`): M1 FAIL (1/4), M2 PASS (3/3), M3 FAIL (3/6), M4 FAIL (1/5), M5 PASS (5/5), M6 PASS (4/4). Medians: conservative 95043, sentinel_e 128066, political_v2 138200, aggressive_v2 -4792.
- 200-seed SCREENS (diagnostic, not counted as rounds; defaults untouched; seeds 1-200 `--bots full --main ...v2`), political_v2 / aggressive_v2 median: none 137606 / -3965; synergy_bp=400 157028 / 2039; synergy_bp=600 175197 / 5151; heat_score_weight=500 144405 / 22715; doj_slope_bp=120 137606 / -14507; retainer=1000,2000,2500 146551 / -3965; seat2_mult_bp=12500 141309 / -3740. No single whitelisted knob made Aggressive's P90/max exceed Political's. Non-list screens (need `--allow-nonlist`, PO approval to adopt): monopoly_slope=30 aggressive_v2 median 239, indicted 8.5%; cooling_base=5 aggressive median 7640; seat2_heat=8 no change in M-counts. Combos: heat_score_weight=500+synergy_bp=600 aggressive median 31867; +monopoly_slope=30 aggressive median 43461, survival 99.5%; heat_score_weight=300+synergy_bp=800+monopoly_slope=20+seat2_heat=8 aggressive_v2 median 97339, P90 296039, max 329748, survival 100%, divest 21%, indicted 0% (aggressive highest ceiling; Political median 197926; M1 3/4, M3 4/6, M4 4/5). This last combo is a blunt 4-knob exploration, not a candidate.

## r02 new targets (PO decision 7, docs/plutocracy-engine-plan.md section 9; not a tuning round)
- New wording (report.py): M1(iii) conservative-role median between 50% and 80% of political-role median (inclusive, integer); M3 indicted row replaced by (a) Aggressive-role loss rate (indicted+bankrupt) <= 20.00% and A P10 < C P10, and (b) frozen `aggressive` bot loss rate >= 10.00% ("n/a (frozen aggressive not in run)" and FAIL if absent); M3 now has 7 rows; M4 top-score share >= 5%. Engine, bots and config defaults untouched.
- `reports/r02-newtargets`: re-judged from `reports/r01-v2main/report.json` (same stats, no re-simulation; seeds 1-1000, `--bots full --main conservative,political_v2,aggressive_v2`). r01 dirs untouched.
- Verdicts: M1 FAIL (2/4; (iii) now PASS at 95043 vs 138200 = 68.8%; fails lowest P90 and lowest max), M2 PASS (3/3), M3 FAIL (3/7; passes role loss 12.80% + P10 -34928 < 90812, margin-call 21.7%, bankrupt 0.2%; fails P90 highest, max highest, frozen aggressive loss 6.50% < 10%, divestiture 71.2% outside 20-50%), M4 FAIL (1/5; fails no-bot-first-on-5, each bot first on >=1, conservative top score 0.00%, aggressive_v2 top score 0.00%; political_v2 passes), M5 PASS (5/5), M6 PASS (4/4).

## r03 sentinel_f (C2+C3 hold) diagnostic (not a tuning round)
- Added bot `sentinel_f` (sentinel_e rule extended: buy seats until C2 then C3 both controlled; skips ever_divested / divest_locked firms; borrow for shortfall, never repay, Standard stances). Added to SENTINELS (M5 now covers a..f), DIAG_BOTS, FULL_ORDER (`--bots full` = 11 bots), DISPLAY_ORDER. Defaults and frozen bots unchanged.
- Run: `--seeds 1-1000 --bots full --main conservative,political_v2,aggressive_v2` -> reports/r03-sentinelf.
- sentinel_f median 103109 (mean 101771, P10 91349, P90 109816, max 124442, 100% survival) vs political_v2 median 138200 (74.6%); sentinel_e 128066. M5 PASS (6/6; 100x103109 <= 110x138200). sentinel_f does not exceed sentinel_e, so M5 did not newly fail.

## screen: aggressive_v3 conglomerate_bp 0/200/400 (SCREEN, not counted as a round)
- Added bot `aggressive_v3` (aggressive_v2 + third controlled firm in Q9-11 when Heat < V3_HEAT_LIMIT=55). In `--bots full` (12 bots), DIAG_BOTS; `--bots all` unchanged.
- Runs: seeds 1-200, `--bots full --main conservative,political_v2,aggressive_v3`, knobs synergy_bp=100 seat1_mult_bp=11013 seat2_mult_bp=13400 seat3_mult_bp=9950 retainer=2310,3850,4620 heat_score_weight=200 doj_slope_bp=300 monopoly_slope=77 seat2_heat=15 cooling_base=4 ltv_bp=5982, conglomerate_bp in {0,200,400}; output in the session scratchpad (v3k0/v3k200/v3k400), not the repo.
- Results (seeds 1-200; verdict counts M1..M6 identical for K=0/200/400: 2/4, 3/3, 4/7 (M3), 1/5 (M4), 6/6, 4/4 => M1 2/4, M2 3/3, M3 4/7, M4 1/5, M5 6/6, M6 4/4).
  aggressive_v3 identical for all K: median 37493, P90 67147, max 72585, indicted 3.50%, bankrupt 2.50%, divest 70.50%, margin-sale 31.50%.
  political_v2 median 128692 P90 137666 max 144867; conservative median 95064 P90 97037 max 98375; frozen aggressive loss 14.50%; sentinel_f median 96489 / 112555 / 129759 for K=0/200/400 (vs political_v2 128692: K=400 exceeds it, K=200 does not).
- Finding: aggressive_v3 is unaffected by conglomerate_bp because it essentially never controls 3 firms (seats 1-20: 0 seeds; 1-300: 5 seeds buy a late C3 seat, none reach 3 controlled). Cause: Q9+ seat cost 25-47k vs cash+D_max room ~15-30k, and Heat often >= 55. Policy as specified cannot reach the K lever.

## screen: aggressive_v4 + M4(iii) change (PO decision 10; SCREEN, not counted as a round)
- Bot `aggressive_v4` (bots.py): key_aggressive events; Standard stance always; target = `_hold_target` (C2 then C3, never C4, skips ever_divested/divest_locked); finance = `sentinel_f_finance` (borrow full shortfall within D_max keeping RESERVE, never repay); actions = prSpin when Heat >= V4_PR_HEAT=55 (once per quarter, `can_spend(pr_cost)`), then buySeat(target) if `can_spend`, then advance. In BOTS, DIAG_BOTS, FULL_ORDER (`--bots full` = 13 bots; `all` unchanged). Frozen bots, goldens and seed-1 hashes unchanged.
- report.py M4(iii): rows only for the Political and Aggressive roles (main[1], main[2]): "<bot> top score on >= 5% of seeds (paired, ties count; PO decision 10; Conservative role exempt)". M4 now has 4 rows. Tests updated (good_world, boundaries, new row-count/exempt test, bots-full is 13, v4 tests); full suite 285 passed (MVE_PROP_GAMES=300).
- `reports/r04-rejudge`: stored-data re-render of `reports/r03-sentinelf/report.json` under the new M4 (no re-simulation; r03 untouched). M counts: M1 2/4, M2 3/3, M3 3/7, M4 1/4 (was 1/5; political_v2 passes top-score 100%, aggressive_v2 0.00% fails; Conservative row removed), M5 6/6, M6 4/4.
- Screen: seeds 1-200, `--bots full --main conservative,political_v2,aggressive_v4`, knobs synergy_bp=100 seat1_mult_bp=11013 seat2_mult_bp=13400 seat3_mult_bp=9950 retainer=2310,3850,4620 heat_score_weight=200 doj_slope_bp=300 monopoly_slope=77 seat2_heat=15 cooling_base=4 ltv_bp=5982, conglomerate_bp K in 0/250/300/350/400; outputs in the session scratchpad (v4k0..v4k400), not the repo.
- M counts by K (M1..M6): K0 4/4,3/3,3/7,1/4,6/6,4/4; K250 same 3/7,1/4; K300 4/4,3/3,4/7,1/4,6/6,4/4; K350 4/7 M3, 2/4 M4; K400 4/7 M3, 2/4 M4 (M1, M2, M5, M6 full at every K).
- aggressive_v4 median/mean/P10/P90/max (survival; indicted; bankrupt; divest; margin-sale): K0 84715/80087/59021/101651/116608 (93.5%; 6.5%; 0; 86.0%; 7.5%); K250 92225/87962/68426/108890/140622; K300 93928/89506/70486/111601/145436; K350 95283/91155/73084/113722/150237; K400 96559/92806/73747/115277/155040 (K>=250: 94.0%; 6.0%; 0; 86.5%; 7.5%).
- Political_v2 128692 / P90 137666 / max 144867; Conservative 95064 / 97037 / 98375 (constant across K); frozen aggressive loss 14.50%. sentinel_e 120890; sentinel_f 96489/116939/121236/125502/129759 for K=0/250/300/350/400 (0.750-1.008 x Political; M5 passes at every K).
- Plan stop-condition check: v4 at K=0 median 84715 is 2.2x v2's 39k (well above) but below the expected ~96k (sentinel_f 96489): PR spending and a 6.5% indictment rate cost it. v4 divestiture rate (86%) is HIGHER than sentinel_f's, so PR at 55 did not pull divest into 20-50%. Margin-sale 7.5% is below the 15-40% band.
- Gates failing at every K: M3 P90 highest (v4 P90 never exceeds Political's 137666; best 115277, -16%), M3 divestiture 20-50% (86.5%), M3 margin-sale 15-40% (7.5%), M4 "each main bot first on >= 1 metric" and "no bot first on all 5" (Political first on all five). M3 max passes only for K>=300 (K300 +0.4% margin, K350 +3.7%, K400 +7.0%). M4(iii) aggressive_v4 top-score share: 0.00/4.00/4.50/6.00/6.50% for K=0/250/300/350/400 (passes at K>=350). No K passes all gates, so per the plan stop condition the PO decides.

## r05/r06 tuning rounds 1 and 2 under PO decision 11 (docs/plutocracy-engine-plan.md section 13)
- report.py M3/M4 rewritten per section 13: M3 P90 row "Aggressive P90 > Conservative P90" (strict); M3 max row unchanged (highest of 3, ties count); divestiture >= 20% (no upper bound); margin-call sale >= 5%; other M3 rows unchanged. M4: FIRST_METRICS = mean, median, P10, P90, max, survival (6); row 1 "no main bot first on all 6"; row 2 "Political and Aggressive roles each first on >= 1 metric (Conservative exempt)"; top-score rows unchanged. Stored report.json already carries `max`, so old reports re-render/re-judge under the new rules (tested). Suite: 286 passed (MVE_PROP_GAMES=300). Defaults and goldens untouched.
- Knobs (both rounds, `--bots full --main conservative,political_v2,aggressive_v4`): synergy_bp=100 seat1_mult_bp=11013 seat2_mult_bp=13400 seat3_mult_bp=9950 retainer=2310,3850,4620 heat_score_weight=200 doj_slope_bp=300 monopoly_slope=77 seat2_heat=15 cooling_base=4 ltv_bp=5982 conglomerate_bp=350 (conglomerate_bp accepted by the whitelist, no --allow-nonlist).
- ROUND 1 `reports/r05-round1` (seeds 1-1000): M1 4/4 PASS, M2 3/3 PASS, M3 7/7 PASS, M4 3/4 FAIL, M5 6/6 PASS, M6 4/4 PASS.
  Failing row: M4 "aggressive_v4 top score on >= 5% of seeds": 4.60% (46 of 1000 seeds; need 50): short by 0.40 pp / 4 seeds.
  aggressive_v4: median 96640 mean 92623 P10 74637 P90 113467 max 162151, survival 94.80% (indicted 5.20%, bankrupt 0.00%), divest 84.40%, margin sale 9.40%. political_v2 median 129223 P90 137453 max 146542; conservative median 95027 P90 97080 max 99020; frozen aggressive loss 16.90%; sentinel_f median 126879 (98.2% of political_v2, vs 110% cap).
- ROUND 2 `reports/r06-round2-heldout` (seeds 1001-2000): ALL SIX PASS (M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4).
  aggressive_v4 top score 6.70% (67 seeds, +1.70 pp); margin sale 6.10% (61 seeds, +1.10 pp, +11 seeds); aggressive_v4 median 96665 P90 116414 max 166385, survival 96.40%, divest 89.10%.
- r05 vs r06: the only verdict that differs is M4 (r05 FAIL 3/4 on aggressive_v4 top-score 4.60%; r06 PASS 4.0/4 at 6.70%). Same config, different seeds: aggressive_v4 top-score share sits about 5% +/- 1.2 pp, so it is a coin flip around the 5.00% threshold, not a robust pass.
- Thin-margin flags (< 3 pp or < 10 absolute seeds): r05 aggressive_v4 top score 4.60% (FAIL, -4 seeds, -0.40 pp); r06 aggressive_v4 top score 6.70% (+17 seeds, +1.70 pp); r06 margin-call sale 6.10% (+11 seeds, +1.10 pp; r05 9.40% +4.40 pp). M4 row 2 passes only on aggressive_v4 first on `max` alone in both rounds (162151 vs 146542, +10.7%; 166385 vs 146035, +13.9%): a single metric carries it. All other gates have >= 3 pp / >= 10 seeds margins (e.g. M1 median ratio 73.5% in [50, 80]).
- Against baseline r04-rejudge (M1 2/4, M2 3/3, M3 3/7, M4 1/4, M5 6/6, M6 4/4): r05 improves M1 (2/4 -> 4/4), M3 (3/7 -> 7/7), M4 (1/4 -> 3/4); r06 improves M4 to 4/4 as well. No metric regresses in either round. KEEP the candidate bundle as the improved config; it is not yet a clean held-out-and-primary pass (M4 fails in round 1). Round 2 "must keep verdicts" is met in the sense that r06 is at least as good as r05 on every M. Defaults not changed; PO decides.

## Round 3: conglomerate_bp 350 -> 400 (single knob vs round 1) — KEEP
Seeds 1-1000 (reports/r07-round3): M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4 (all pass). Held-out seeds 1001-2000 (reports/r08-round3-heldout): all pass. Versus r05 (M4 3/4 at 350): M4 now passes; no regression. aggressive_v4 median 98074 / P90 115412 / max 167169; sentinel_f median 131129 vs Political 129223 (ratio 1.015, M5 limit 1.10). Defaults not yet changed.

## defaults adopted (PO decision 12)
- config.py: Config defaults are now the round-3 bundle (synergy_bp=100, seat1/2/3_mult_bp=11013/13400/9950, retainer=(2310,3850,4620), heat_score_weight=200, doj_slope_bp=300, monopoly_slope=77, seat2_heat=15, cooling_base=4, ltv_bp=5982, conglomerate_bp=400; all else unchanged). The old values live on as `config.SPEC_V2` (conglomerate_bp=0).
- montecarlo.py: `--bots` default `full` (13 bots; `all` = original seven), `--main` default conservative,political_v2,aggressive_v4 (`report.DEFAULT_MAIN`; `report.MAIN` stays the original trio as library/stored-report fallback; with `--bots all` and no `--main` the original trio is used).
- Spec-pinned tests (U1..U18, formulas, settlement/offices/heat/events/engine/state/properties, frozen-bot seed-1 hashes, v3-vs-v2 prefix test) construct state from SPEC_V2 with their expected values untouched (tests/spec_v2.py helper). Golden: `golden/` regenerated under the new defaults (generated twice, byte-identical); old set kept as `golden_spec_v2/` (`golden.py --spec-v2`), and tests/test_golden.py checks a seed sample of both.
- Verification: `montecarlo.py --seeds 1-1000 --out reports/r09-new-defaults` (no --knob, default bots/main) vs reports/r07-round3: report.md differs only on the provenance line "knob overrides differing from defaults" (r07 listed the 12 knobs, r09 lists none); every stat, verdict, top-score share, calibration, M6 target, config dump and state hash in report.json is identical. Verdicts: M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4.

## FX4 repeat under aggressive_v5 (PO decision 15; the single counted repeat): `reinforce_gain=10`, `--main conservative,political_v3,aggressive_v5 --bots full` (15 bots) — NOT CLEAN (one row fails on each seed block)
- Config: defaults plus knob reinforce_gain=10 only (the FX4 candidate); no code, default, goldens or engine change except the new bot/preset (aggressive_v5 = dfbbc2a4adfef001-derived: C2+C3 from Q1 with re-buy, full-shortfall borrow never repaid, Standard to Q10 then Gouge from Q11, seat 3 of controlled firms, plain political event rule, PR at Heat >= 55, no offices). Screen seeds 1-200: 158278 / 79785 / 190277 / 219602 / 9600 (median / P10 / P90 / max / surv_bp).
- r12-v5 `reports/r12-v5` (seeds 1-1000): M1 4/4, M2 3/3, M3 6/7 (FAIL), M4 4/4, M5 6/6, M6 4/4.
- r13-v5-heldout `reports/r13-v5-heldout` (seeds 1001-2000): M1 4/4, M2 3/3, M3 6/7 (FAIL, same row), M4 4/4, M5 6/6, M6 4/4.
- Failing row (both blocks): M3 "Aggressive-role loss rate <= 20% and P10 below Conservative-role P10": loss 2.80% (r12) / 2.30% (r13) passes, but A P10 = 91364 vs C P10 = 90794 (r12, +570, 0.63% above C) and 90907 vs 90549 (r13, +358, 0.40% above C). The Aggressive role's P10 sits just ABOVE Conservative's, because the 2-3% loss tail is too small to pull P10 down; the row requires it below.
- aggressive_v5 vs r10/r11's aggressive_v4: r12 median 156765 / P10 91364 / P90 192787 / max 224839 / survival 97.20% (v4: 98074 / 76181 / 115412 / 167169 / 95.00%); r13 155531 / 90907 / 194563 / 220877 / 97.70% (v4: 98241 / 79118 / 119078 / 171120 / 96.40%). political_v3 r12 162540 / 155922 / 167255 / 170192, r13 162267 / 155800 / 167007 / 170273; conservative r12 95027, r13 94847. Frozen aggressive loss 16.90% / 17.20%; divest 58.0% / 57.0%; margin-sale 15.10% / 14.10%; bankrupt 0.00%.
- Versus r10/r11 (political_v3 + aggressive_v4): r10 failed M3 max (A 167169 < P 170192, -3023), M4 "no bot first on all 6" (political_v3 6 of 6), M4 row 2 (aggressive first on none) and M4 top-score 0.10%; r11 failed only M4 top-score 0.10%. With v5 all of those pass: M3 max A=224839 vs 170192 (+32%, r13 +30%); M4 first-metrics political_v3=4, aggressive_v5=2 (p90, max); top score political_v3 51.90% / aggressive_v5 48.10% (r13 51.60% / 48.40%); M2 median P 162540 vs A 156765 (+3.7%, r13 +4.3%). Only the M3 P10 row is new (it passed in r10/r11 with v4's low P10). KEEP aggressive_v5 vs v4 (7 failing rows over r10/r11 reduced to 1 per block); REVERT is not warranted, but FX4 is not a clean all-PASS, which per the stop rule goes back to the planner/PO (no further repeat allowed).
- Thin margins (< 3 pp or < 10 seeds): M3 P10 row FAIL by 570 (0.63%) and 358 (0.40%); M2 "Political median highest" passes by 5775 (3.7%) / 6736 (4.3%) in median value, i.e. Political stays on top of Aggressive by only about 4%, a thin margin in the value sense; no seed-share row is within 10 seeds (top-score shares 48.10%/48.40% for v5 vs 5% threshold). All other rows have wide margins (M3 divest 58%/57% vs >= 20%, margin sale 15.1%/14.1% vs >= 5%, frozen loss 16.9%/17.2% vs >= 10%, M1 median ratio 58.5% in [50, 80], M5 worst sentinel_f 131129 vs 178794 cap, M6 deltas <= 0.12 pp vs 1.00 pp).

## M3 verdict-row rewrite (PO decision 16; NOT a counted round, no knob/bot/engine/config change)
- report.py: M3 row "Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive P10 < Conservative P10" replaced by "... <= 20% AND Aggressive-role mean of the bottom decile < Conservative-role mean of the bottom decile". Bottom decile = lowest ceil(n/10) final scores per bot, mean by integer tdiv; new stats key `bottom_decile_mean` (report.json) and a "bottom-decile mean" column in report.md's per-bot table. New informational row (id INFO, result INFO, outside M1..M6 totals) "Aggressive P10 vs Conservative P10". M3 stays 7 verdict rows.
- Re-judged with reinforce_gain=10, `--main conservative,political_v3,aggressive_v5`: reports/r14-bd (seeds 1-1000) and reports/r15-bd-heldout (seeds 1001-2000). All non-new stats identical to r12-v5 / r13-v5-heldout.
- r14-bd: M3 7/7 PASS (loss 2.80%; bottom-decile mean A=55458 < C=89340); informational P10 A=91364 C=90794. r15-bd-heldout: M3 7/7 PASS (loss 2.30%; A=59493 < C=89439); informational P10 A=90907 C=90549. All of M1-M6 pass in both.

## Defaults adopted (PO decision 17, FX6; NOT a counted tuning round)
- Adopted after the FX5 review (PASS-WITH-NOTES, no BLOCK; suite 394 passed before this step) and BR02 AMBER (reports/br02: best exploit validate median 108.7% of political_v3, AMB-1 and AMB-3, not RED).
- config.py: default `reinforce_gain` 25 -> 10. `SPEC_V2` now pins `reinforce_gain=25` explicitly (it would otherwise inherit the class default). tests/test_formulas.py `test_tuned_defaults_and_spec_v2_preset`: `changed` now includes "reinforce_gain", so the test pins it.
- report.DEFAULT_MAIN and classify.DEFAULT_ROLES / DEFAULT_ROLE_PRESETS (changed together): conservative, political_v3, aggressive_v5 (presets CONSERVATIVE, POLITICAL_V3, AGGRESSIVE_V5). The PO-12 trio stays reachable (`--main conservative,political_v2,aggressive_v4`, `--roles CONSERVATIVE,POLITICAL_V2,AGGRESSIVE_V4`); `report.MAIN` (original trio) is unchanged. montecarlo.py docstring and `--main` help updated.
- No engine rule, bot, or other config changed. Tests that asserted the old defaults were updated (they now use reinforce_gain=25 as the non-default value, and the classifier fixtures pass roles=("conservative","political_v2","aggressive_v4") explicitly).
- Goldens: `golden/` regenerated twice, byte-identical to each other AND to the stored set (0 of 600 files changed): none of the golden bots (conservative, political, aggressive, the frozen trio) ever plays `reinforce`, so gain 25 vs 10 never matters. `golden_spec_v2/` regenerated with `--spec-v2` for the check and identical (unchanged on disk).
- INC-4 trap (br00 references were made at gain 25): a defaults run of montecarlo.py on seeds 1001-1500 and 1-200 vs reports/br00-ref-validate / br00-ref-train: conservative, aggressive_v4, sentinel_e, sentinel_f (and the frozen political, aggressive, aggressive_v2, aggressive_v3) are IDENTICAL. `political_v2` DIFFERS (it Reinforces when Loyalty < 60): validate median 129296 -> 128845, mean 127583 -> 127393, P90 137330 -> 137092, max 145355 -> 144903; train mean 127304 -> 127104, P90 137666 -> 137330 (median, P10 unchanged). Per the brief the br00 reference reports were regenerated under the new defaults (`montecarlo.py --seeds 1-200` / `--seeds 1001-1500`, no flags; they now hold 15 bots and the new main trio). Old copies were not kept in the repo.
- Final check (no flags, defaults): `reports/r16-defaults` (seeds 1-1000) vs `reports/r14-bd`, and `reports/r17-defaults-heldout` (1001-2000) vs `reports/r15-bd-heldout`: report.json equal except `provenance.knob_overrides_differing_from_default` (r14/r15 list reinforce_gain=10, r16/r17 list none); report.md differs only on the matching "knob overrides differing from defaults" line. Every stat, verdict, top-score share, calibration, M6 target, config dump and state hash is identical. Verdicts M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4 on both.
- Spec amended to v2.2 (docs/plutocracy-mve-spec-v2.md).
- Suite after FX6: `cd tools/mve_ref && MVE_PROP_GAMES=300 python3 -m pytest -q` = 394 passed (no tests added or removed; one renamed: test_reinforce_defaults_unchanged -> test_reinforce_defaults_adopted).
