# Plutocracy MVE: tuning opinion after the 120-evaluation knob search

Status: planner opinion (Opus). No simulations run by the author. Sources: `docs/plutocracy-engine-plan.md` s5-8, `docs/plutocracy-tuning-diagnosis.md`, `tools/mve_ref/TUNING_LOG.md`, spec v2 s8-10, `tools/mve_ref/reports/r01-v2main/report.md`.

## 1. Verdict
The three persistent failures come from how the targets are defined. More knob search will not fix them. The PO should redefine the targets, not add rules. The search also found its 19/27 configs by undoing a deliberate v2 fix: synergy 700 is higher than v1's +500 bp, the value that v2 change 1c cut to +200 because takeovers paid back too fast. Those configs should not become defaults as they stand.

## 2. Target changes (exact wording)
**M1(iii)**: the "85%" rule cannot pass together with M5. Measured at defaults, sentinel_e (C2 hold, one decision) is 1.35x Conservative. M5 needs Political >= sentinel_e / 1.10, which means Political >= 1.23x Conservative. M1(iii) needs Political <= 1.18x. The two can only both pass if 2-firm control is made nearly worthless, and control is the core verb of the game. Conservative (no control ever) should be the floor of the ladder, not a near-equal.
- New text: "Conservative median is between 50% and 80% of the Political-role median (100*C >= 50*P and 100*C <= 80*P)." The lower bound keeps safe play from being a trap. The upper bound makes engaging with the game pay.

**M3 indicted 10-30%**: this measures how reckless one bot is, not whether the game has a cliff. aggressive_v2 is built to be disciplined (PR at 45, nothing bought after Q8), so 0% indictments is that bot playing well.
- New text: "Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive P10 < Conservative P10" (the downside is real). Add "Reckless reference (frozen `aggressive`, spec 9.3 policy) loss rate >= 10%" (the Heat brake still bites on over-extension).

**M4 Aggressive top-score share >= 10%**: on paired seeds this largely repeats M3 "highest P90/max". Shared events correlate the bots, so it is stricter than M3 for no design reason.
- New text: "Each main bot has the top paired score on >= 5% of seeds."

**M5**: keep 1.10x, including sentinel_e.

## 3. Rule / knob guidance
- No new structural rules.
- Limit the search space so it respects the v2 intent:
  - `synergy_bp` <= 400
  - seat multipliers within +/-5% of 11000/14000/10000
  - `monopoly_slope` >= 35
  - `cooling_base` 3-4
  - `seat2_heat` >= 10

  "Heat as the anti-snowball brake" is a design pillar. Lowering the slope to 27 while raising synergy turns the brake off.
- Prefer configs where Political is 1.3-1.7x Conservative, not 1.9x.

## 4. Search-method warnings
- At n = 200, the standard error of a 10% rate is about 2.1 pp. The 10%, 20% and 5% thresholds are inside the noise.
- Picking the best of 120 configs on the same seeds inflates its score (winner's curse). 19/27 is optimistic.
- Counting passed sub-criteria rewards knife-edge passes. Rank configs by their minimum normalised margin instead.
- The bots are fixed scripts. Knobs can pass by exploiting bot thresholds (PR at 45, the 3000 reserve). No best-response check exists.
- The multi-knob bundle breaks protocol step 1 (one knob per round). The PO must explicitly accept the bundle as round 1.

## 5. Ordered next steps (6-round protocol)
0. (Not a round.) PO adopts the section 2 wording. Change `report.py` judging and re-judge the stored reports.
1. (Screens, not counted.) Run the constrained search on seeds 1-200 with a margin objective. Take the top 5 to seeds 1-1000.
2. Round 1: the PO-accepted bundle, on seeds 1-1000.
3. Round 2: the same config on held-out seeds 1001-2000. It must keep its verdicts.
4. Rounds 3-4: single-knob fixes for the remaining failures, keep/revert per step 4.
5. Round 5: a best-response check. Add sentinels `f` (C2+C3 hold, Standard) and `g` (C2 hold + Regulator only). Any sentinel above 1.10x Political means the design has a gap; escalate to the PO rather than tune further.
6. Round 6: reserve. Then PO approval, and update defaults, pinned tests and golden files together.
