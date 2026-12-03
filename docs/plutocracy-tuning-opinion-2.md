# Plutocracy MVE: tuning opinion 2 (Aggressive ceiling under the v2 constraints)

Status: planner opinion (Opus). I ran no simulations. Sources: engine plan s5-9, `docs/plutocracy-tuning-opinion.md` (opinion 1), spec v2 s6-10, `tools/mve_ref/TUNING_LOG.md`, and the scratchpad search logs `s1.jsonl` (unconstrained, 109 rows) and `s2.jsonl` (constrained). Note: s1 was scored with the old M3 (6 rows, indicted 10-30%), so its totals are out of 27. s2 uses the r02 targets.

## 1. Verdict
Take **option 3**: a narrow rule change plus a new Aggressive bot. Reject option 1, because the logs already show it fails, so there is nothing left to screen. Reject option 2, because it would approve a strategy that is strictly dominated. Keep every constraint from opinion 1.

The rule change adds a synergy term that applies **only from the 3rd controlled firm onward**. Its default is 0, which reproduces spec v2 exactly. It gives the full monopoly a reward, while the 2-firm economics that change 1c fixed stay untouched and the Heat brake stays on.

No config in s1 or s2 produces the intended ladder without a structural conflict (section 2).

## 2. What the search logs show
1. **The ceiling depends on monopoly_slope, not on synergy.** The same configuration at synergy 700 is shown first at slope 27, then at slope 39:
   - ref4 -> ref25: Aggressive P90 239k -> 55k.
   - ref1 -> ref7: Aggressive P90 226k -> 56k.
   - ref37 -> ref52: Aggressive P90 221k -> 74k.

   High synergy with a working brake also fails:
   - rand17 (synergy 850, slope 43): P90 104k vs Political 219k.
   - rand9 (750 / 50): 74k.
   - rand15 (800 / 57): 49k.
   - rand10 (700 / 54): 50k.

   Even slope 29-31 kills the tail (rand5, rand7, rand21, rand28). Every s1 row where Aggressive P90 beats Political P90 has slope <= 27.
2. **The s1 winners reach the ladder by switching the brake off.** Every total-19 row (ref28, ref32-38, ref45/46/49/50/54/55) has all of these:
   - slope 27, about half of spec 50;
   - synergy 700-900, above v1's 500;
   - seat1 multiplier 10050, which is -8.6%;
   - doj_slope 80-158;
   - Aggressive indicted 0.00%.

   Their passive 2-firm hold also inflates: sentinel_e is about 170k, against 128k at defaults, which is about 0.94x Political. "Highest ceiling with real wipeout risk" turns into "highest ceiling, no risk".
3. **Under the constraints (s2), Aggressive is strictly dominated.** Its median is about 20-40k and its P90 and max are about 55-73k, against Conservative at about 95k / 97k. Aggressive_v2 is divested in 56-81% of runs. It takes C3 by Q8, then carries Heat for 4+ quarters at slope >= 35.
4. **Answer to "is there a conflict-free config?"** No. No s2 row has Aggressive P90 >= 100k. Every s1 row with the intended ladder shape breaks slope >= 35, synergy <= 400 and the seat-multiplier band all at once. The least-conflicting shape match is **ref32**:
   - synergy 700, seat1 10050, heat_w 750, doj 104, slope 27, seat2_heat 11, cooling 4, ltv 4645;
   - Political median 180k, Aggressive P90 245k, Conservative median 96.8k.

   I name it as a reference point only, not as a candidate.

## 3. Options assessed
| Option | Assessment |
|---|---|
| 1. Synergy 700-800 with slope >= 35 | **Reject.** Already tested in s1 (ref7, ref25, ref52, rand9, rand10, rand15, rand17): P90 stays at 49-104k against Political's 185-219k. Synergy also scales every 2-firm hold, so sentinel_e and Political rise together and the gap never closes. |
| 2. Redefine M1(ii), M3 P90/max and M4 | **Reject.** In s2 Aggressive is below Conservative on median, P90 and max. Changing the targets would approve a trap strategy and remove the top rung of the ladder. Keep it only as the last-resort fallback in step 7. |
| 3. Rule change, plus a bot policy change if needed | **Accept**, in the narrow form below. It is the only option that keeps the brake, keeps 1c, and still makes the full monopoly pay. |

## 4. Decision (exact parameters and wording)
**Rule (spec 6.4 amendment, new knob `conglomerate_bp`, default 0):**
```
synergy_i = synergy_bp * (n - 1) + conglomerate_bp * max(0, n - 2)    n = number of controlled firms
```
Integer bp. It goes inside the existing M clamp (-3000, 6500).
- At n <= 2 the result is identical to spec v2. This leaves unchanged: Political, sentinel_e, the C2 payback table (8.1), Conservative, M6 and every golden file at the default.
- Whitelist range: 0-1500.
- Screen values: 0, 400, 800, 1200. As a reference, the s1 winners gave about 1400 bp per firm at n = 3.

**Constraints:** unchanged from opinion 1 and PO decision 7.5:
- synergy_bp <= 400;
- seat multipliers within +/-5%;
- monopoly_slope >= 35;
- cooling 3-4;
- seat2_heat >= 10.

**Bot (only if step 3 fails):** `aggressive_v3`, a new name; v2 stays frozen. It plays "assemble late", the posture spec 8.3 calls survivable:
- C2 control as in v2.
- Buy C3 seat 1 when surplus allows.
- Buy C3 seat 2 only in Q9-Q11, and only if Heat + seat2_heat + 15 < 61. The 15 is a one-quarter estimate of excess at slope 50 with S_ctrl about 7000.
- PR at Heat >= 45.
- Never C4.

The PO confirms this policy before it is coded (plan R3: the bots are planner-invented).

**Targets:** no change to the r02 wording. Add one screen gate (not a new M row): `sentinel_f` (hold C2+C3) has median <= 1.10x Political. Opinion 1 scheduled it for R5. It moves to the screens, because this rule is the one most likely to make a passive 3-firm hold dominant.

## 5. The earlier concern (spec v2 change 1c, Heat as the brake)
The concern stands, and option 3 resolves it rather than overriding it:
- **Change 1c** is about 2-firm (C2) payback. The new term is zero at n <= 2, so 1c holds unchanged.
- **The brake** stays at slope >= 35 and cooling 3-4. The new reward exists only while three firms are held, and holding three firms is exactly what drives S_ctrl excess. The ceiling is therefore paid for with DOJ exposure: the gamble with real wipeout risk that the ladder intends.

The s1 high-synergy configs stay rejected as defaults.

## 6. Risks and open questions
- **R-a, the brake beats any reward.** At slope >= 35 Heat may divest the 3rd firm before the bonus is booked, whatever the value of K. This is why steps 3 and 4 exist; step 7 is the stop condition.
- **R-b, a sentinel_f exploit.** A passive C2+C3 hold may beat Political. The step 3 gate catches this. If it fires, cap the term at n = 3 or raise seat2_heat. Escalate rather than tune.
- **R-c, the bot is tailored to the target.** Fitting v3 to the target is a best-response risk. Report v2 alongside it, and keep the frozen `aggressive` loss rate >= 10% row as the brake check.
- **R-d, structural change.** Plan stop condition 4 applies: PO approval is needed for the new knob.
- **R-e, the same seeds and n = 200.** The winner's curse from opinion 1 still applies. R2 runs on held-out seeds.
- **Open question for the PO:** does the 8.3 reading "monopoly survivable only if assembled late" become an explicit design intent for the tutorial and UI? If not, v3's timing rule looks like an exploit.

## 7. Ordered next steps with acceptance checks
1. **PO approves** `conglomerate_bp` (stop condition 4 lifted for it only) and section 4. Record this as PO decision 8 in engine plan s9.
2. **Implement the knob with default 0.**
   - Run `cd tools/mve_ref && /usr/local/bin/python3 -m pytest`. Expected: all pass, and the pinned seed-1 hashes are unchanged.
   - Rerun `--seeds 1-1000 --bots full --main conservative,political_v2,aggressive_v2`. Expected: stats and verdicts identical to `reports/r02-newtargets`.
3. **Screen 1**, not counted as a round.
   - Seeds 1-200, `--bots full` plus `sentinel_f`.
   - Base config: the top s2 row by min-margin.
   - Run `conglomerate_bp` in {0, 400, 800, 1200}.
   - Gate: all of these hold:
     - Aggressive P90 > Political P90;
     - Aggressive max > Political max;
     - Aggressive-role loss <= 20%;
     - frozen `aggressive` loss >= 10%;
     - sentinel_f and sentinel_e median <= 1.10x Political;
     - Political median still highest.
4. **If no value passes:** the PO confirms the v3 policy, then `aggressive_v3` is implemented and step 3 is repeated with `--main conservative,political_v2,aggressive_v3`. Same gate.
5. **R1:** the best passing config on seeds 1-1000. **R2:** the same config on seeds 1001-2000. Verdicts must hold, with M1-M5 all PASS as the target.
6. **R3-R5:** single-knob fixes, then the opinion 1 best-response round with sentinel_g.
7. **Stop:** if steps 3-4 fail at K = 1200 with v3, hand back to the PO. The remaining choice is then explicit:
   - **(a)** Accept slope 27 (brake weakened), with ref32 as the base; or
   - **(b)** Option 2 fallback wording: "M3(i): Aggressive-role max is highest of the three, and Aggressive-role P90 >= Conservative-role P90". M1(ii) changes to "lowest P90 - P10 spread". Option 2 is only acceptable if Aggressive's median is >= 50% of Conservative's, so that it is not a dominated strategy.
