# Plutocracy MVE: tuning opinion 3 (why the Aggressive ceiling is unreachable)

Status: planner opinion (Opus). I ran no simulations. This session had no shell, so every number below comes from stored report files, or from linear interpolation between them, and is marked as such. Sources:
- `docs/plutocracy-engine-plan.md` sections 5-11;
- opinions 1 and 2;
- spec v2 sections 6-10;
- `tools/mve_ref/TUNING_LOG.md` (r02, r03 and the v3 screen);
- `tools/mve_ref/bots.py`, `config.py`, `heat.py`, `settlement.py`;
- scratchpad reports `k0`, `k400`, `k800`, `k1200`, `v3k0`, `v3k200`, `v3k400`, plus `s2.jsonl`.

All screens use the same base config (synergy 100, seats 11013/13400/9950, retainers 2310/3850/4620, heat_w 200, doj 300, slope 77, seat2_heat 15, cooling 4, ltv 5982) on seeds 1-200.

## 1. Verdict
**The ceiling is reachable under the constrained config. The Aggressive bot is what cannot reach it.**

The passive C2+C3 hold `sentinel_f`, under the same constraints (slope 77, which is above the >= 35 floor), already shows the intended Aggressive profile at moderate `conglomerate_bp`:
- P90 and max above Political;
- P10 below Conservative;
- divested in about half of runs.

`aggressive_v2` and `aggressive_v3` lose because of their own policy. They play Predatory, spend on PR and get divested out of C1. That is not a rule failure.

Option A as worded ("earlier C3, Q4-8") is already what v2 does: `_lean_target` goes after C3 straight after C2, through Q8. A has therefore already failed.

**Recommendation:** a different bot, `aggressive_v4` (a Standard-stance monopolist), screened at `conglomerate_bp` in {0, 250, 300, 350, 400}. Add one narrow target fix, M4(iii) (section 6). No new rule and no economy re-open.

## 2. Evidence
`political_v2` is K-independent: median 128692, P90 137666, max 144867. Conservative: median 95064, P10 90729, P90 97037, max 98375.

| K (`conglomerate_bp`) | sentinel_f median | P10 | P90 | max | divest | loss |
|---|---:|---:|---:|---:|---:|---:|
| 0 | 96489 | 73618 | 114339 | 120144 | 52.5% | 0% |
| 200 | 112555 | 75759 | 132532 | 138862 | 52.5% | 0% |
| 400 | 129759 | 75759 | 150010 | 157570 | 52.5% | 0% |
| 800 | 164713 | 75759 | 185834 | 195252 | 52.5% | 0% |
| 1200 | 198911 | 75759 | 222425 | 234008 | 52.5% | 0% |

By contrast, `aggressive_v2` at every K has median 39087, P90 67828 and max 72585, and is divested in 70.5% of runs. `aggressive_v3` is identical at every K.

Linear interpolation (not measured) gives a K window for a C2+C3 holder:
- P90 above Political for K above about 260;
- max above Political for K above about 265;
- median below Political for K below about 385.

Inside the window the margins are only about 4%.

## 3. Where the aggressive path loses money (from the code)
1. **Predatory stance (the main sink).**
   - What the rule does: `aggressive_lean_finance` sets every controlled firm to Predatory while S_ctrl < 6000. Predatory applies -800 bp to margin, so C1 runs at 1200 instead of 2000 bp (-40%) and C2 at 700 instead of 1500 (-53%).
   - Effect on value: V = 12 x smoothed profit, so equity, score and collateral (Vc) all fall immediately. Spec 7: C1's V goes from 48000 to 40272 in Q1.
   - Effect on credit: D_max falls with collateral, so C3 seat 1 (about 26k) never fits. This is the "25-47k vs 15-30k room" in the v3 log.
   - Why it never pays back: Predatory only pays at share equilibrium, which arrives after Q8 (spec 8.2). sentinel_b (always-Predatory C1) scores 85454 against Conservative's 95064.
2. **Heat from the stance turns into cash burn.**
   - Two Predatory firms add +6 Heat per quarter against cooling of 4. Rising share adds excess at slope 77, and seat 2 adds +15.
   - From Heat 45 the bot buys PR at 8000 each quarter, with returns falling 15, 12, 9, 6, 3. That is roughly 8% of a Conservative final score per use.
3. **The divestiture hits C1.** `_pick_divest_firm` takes the controlled firm with the largest V, which under these stances is C1.
   - C1 seat 2 is sold at 50% of V/3, and control of the starting firm is lost.
   - `_lean_target` never re-buys C1 (it only looks at firm indices 1-3, that is C2-C4), so the loss is permanent.
   - This happens in 70.5% of runs.
4. **Seat premia.** Control costs (1.10 + 1.34) x V/3 for 2 x V/3 of equity, about 0.44 x V/3 lost up front. That is recoverable through cashflow, so it is a minor cost.
5. **Interest is not the problem.** It is 4-6% on debt against an equity yield of about 8.3% per quarter, so carry is positive. Margin-call sales (70% of V/3) are secondary, at 31.5% of runs.
6. **The Heat score penalty is small** at heat_w 200 (Heat 60 costs 12k).

sentinel_f avoids items 1-3. It plays Standard, buys no PR, and borrows the full shortfall without repaying. It therefore affords C3 and, about half the time, holds three firms to Q12.

## 4. Options assessed
| Option | Assessment |
|---|---|
| A. Earlier C3 (Q4-8) | **Reject.** v2 already does this (it targets C3 straight after C2, through Q8). The blocker is stance and Heat, not timing. |
| A'. New bot `aggressive_v4` (Standard monopolist) | **Accept.** The logs show the mechanics deliver the ceiling for a Standard C2+C3 holder. Cheapest option, and no rule change. |
| B. Another rule change | **Not needed.** `conglomerate_bp` already works; it just needs a bot that reaches n = 3. If v4 fails, the candidate is B1 below, for the PO only. |
| C. Relax M1(ii), M3 P90/max and M4 for v2/v3 | **Reject for v2/v3.** It would approve a dominated strategy: v2's median of 39k is 41% of Conservative's, below opinion 2's 50% floor. The only part of C to adopt is the M4(iii) fix in section 6. |
| D. Re-open seat prices or interest | **Reject now.** Interest is not a sink (item 3.5). Seat premia are minor (item 3.4). |

B1 (only if v4 fails; spec 6.3, needs PO approval): a new knob `mod_predatory_bp` already exists on the 9.4 list, so this would be a value change from -800 to about -400, not a new rule. It must not change M6 calibration targets, and it would require recomputing 8.2. I flag it and do not recommend it.

## 5. Decision (exact parameters)
**Bot `aggressive_v4`** (new name; all earlier bots stay frozen; needs PO confirmation, plan R3):
- **Event key:** `key_aggressive`.
- **Stances:** Standard on every controlled firm, always.
- **Targets:** first of C2, C3 that is not controlled, never divested and not divest-locked (exactly `_hold_target`). Never C4.
- **Finance:** borrow the shortfall for all missing seats of the target (else for one seat) within D_max, keeping RESERVE. Never repay. This is exactly `sentinel_f_finance`.
- **Actions:**
  - `prSpin` when Heat >= 55, the quarter is not in `pr_log` and `can_spend(pr_cost)`;
  - then `buySeat(target)` if `can_spend`;
  - then `advance`.

  Why PR at 55: -15 keeps Heat under DOJ's 61 without paying for PR every quarter. It is the one active difference from sentinel_f, and it should pull divest from 52.5% into the 20-50% band.

**Screen grid:** K in {0, 250, 300, 350, 400} (whitelist 0-3000; decision 9 capped screens at 400). Base config unchanged.

## 6. Target conflict found on the way (M4 Conservative share)
Political P10 (115900) is above Conservative's max (98375) in every k-screen, so Conservative essentially never has the top paired score (1.5%). M4(iii)'s Conservative row cannot pass together with M2(iii) and M1(iii). Conservative is meant to be the floor.

New wording: **"M4(iii): the Political and Aggressive roles each have the top paired score on >= 5% of seeds. The Conservative role is exempt (covered by M4(ii), first on >= 1 metric)."**

This does not approve a dominated strategy: Conservative stays the safe floor (M1).

## 7. Risks and open questions
- **R1, a narrow window.** The window is K about 265-385 with about 4% margins, which is inside 200-seed noise for P90 and max. Require margins of >= 3% at the screen, then confirm on 1000 seeds and on held-out seeds.
- **R2, PR and event choices shift v4 away from sentinel_f.** v4 may land outside the interpolated window. The grid covers 0-400 for this reason.
- **R3, a passive-ish Aggressive.** v4 is "buy two firms and hold", with PR as its only verb. For the PO: is the intended monopoly fantasy satisfied by this in the MVE? If not, this is a game-design gap (Predatory never pays within 12 quarters), not a tuning gap.
- **R4, a sentinel_f exploit.** M5 must keep sentinel_f at or below 1.10x Political, which interpolation says holds for K <= 400.
- **R5, M4(i)/(ii).** These still need Political not to be first on every metric. v4 taking the top P90 fixes this as a side effect.
- **Open question:** does the PO accept 0% Aggressive indictments? r02's M3 only bounds loss at <= 20% and puts the brake check on the frozen `aggressive` (14.5%, PASS). Divestiture, not indictment, would be the Aggressive downside.

## 8. Ordered next steps with acceptance checks
1. **PO decision 10:** approve `aggressive_v4` (section 5), the M4(iii) wording (section 6) and the K grid. Record it in engine plan section 12.
2. **Implement v4** in `tools/mve_ref/bots.py` (in `BOTS` and `DIAG_BOTS`), and the M4(iii) change in `report.py`.
   - Run `cd tools/mve_ref && /usr/local/bin/python3 -m pytest`. Expected: all pass, and the pinned seed-1 hashes of all existing bots are unchanged.
3. **Screen** (not a round), for each K in {0, 250, 300, 350, 400}:
   - `/usr/local/bin/python3 tools/mve_ref/montecarlo.py --seeds 1-200 --bots full --main conservative,political_v2,aggressive_v4` with the v3-screen base knobs plus `--knob conglomerate_bp=K`, output to the scratchpad.
   - Gate, all must hold:
     - (a) A P90 >= 1.03 x P P90 and A max >= 1.03 x P max;
     - (b) P median >= 1.03 x A median, and P median highest of the three;
     - (c) A median >= 0.5 x C median;
     - (d) A loss <= 20%, A P10 < C P10, frozen `aggressive` loss >= 10%;
     - (e) A divest between 20% and 50%;
     - (f) sentinel_e and sentinel_f median <= 1.10 x P;
     - (g) M6 PASS.

   Expected at K = 0 (the diagnosis check): v4 median well above v2's 39k, about sentinel_f's 96k. If it is not, the diagnosis in section 3 is wrong; stop and re-plan.
4. **R1:** the passing K with the largest minimum margin, on seeds 1-1000. M1-M6 must all PASS.
5. **R2:** the same config on seeds 1001-2000. Verdicts must be unchanged.
6. **PO approval,** then defaults, pinned tests and golden files are updated together.

## 9. Stop condition
Stop tuning and hand back to the PO if any of these happens:
- step 3 gives no K that passes (a)-(g);
- R1 or R2 loses any verdict;
- the K = 0 check fails.

The PO then decides between:
- **(i) Accept a dominated Aggressive, made explicit.** M3(i) becomes "Aggressive-role max is highest of the three, and Aggressive-role P90 >= Conservative-role P90". This is honest only if the Aggressive median is >= 50% of Conservative's; v2 fails that.
- **(ii) Re-open the design.** Predatory economics (B1), or the meaning of the Aggressive role.

No further knob search, rule knobs or bot variants without a new planner opinion.
