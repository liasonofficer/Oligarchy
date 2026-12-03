# Plutocracy MVE: BR01 RED, fix plan

Status: planner output, 2026-12-03. Inputs: `tools/mve_ref/reports/br01/report.md` and `winners.json`, `docs/plutocracy-best-response-plan.md` (sections 6, 9, 10), `docs/plutocracy-mve-spec-v2.md` (6.4-6.9, 9.4, 9.5, 10), `docs/plutocracy-engine-plan.md` (sections 8-17), `tools/mve_ref/{config,offices,settlement,heat,formulas,bots}.py`, `bestresponse/{policy,genome,evaluate}.py` and `TUNING_LOG.md`.

**Evidence labels used below.** *measured* means a number from a report or log in the repo. *est.* means a hand calculation from the formulas in code. *to measure* means FX0 below must produce it. This planning session had no shell, so **no new experiment was run**. Every ranking in section 3 is therefore a prediction, and FX0 has to confirm it before any code changes. FX0 costs about 2 minutes of machine time.

## 0. Goal

Turn BR01's RED into a balance the PO can sign off. In the design ladder, Conservative is safe at about 95k. Political has the best median among natural strategies. Aggressive has the highest ceiling and carries real loss risk. The fix must:

- remove the part of the exploit that is a pricing bug;
- make the Political reference bot as strong as a competent natural player;
- re-pass M1-M6;
- get a non-RED verdict when best response is re-run (BR02).

## 1. Decisions made (with reasons)

| # | Decision | Reason |
|---|---|---|
| D1 | **Promote and fix, do not nerf to political_v2.** Fix the one real pricing bug: Reinforce is a cheaper upkeep than the retainer. Then replace the Political role bot with a competent natural bot, `political_v3`. Do not cut the economy until the best response sits near political_v2's 129k. | Most of the 27% gap comes from political_v2 playing badly (section 2.3), not from a broken economy. Cutting the economy enough to pull a competent player down to about 132k would also drag natural Political play to roughly 110-120k (est.). C/P would then reach 79-86%, which breaks M1(iii) (<= 80%), and it would undo the "offices pay" fantasy. |
| D2 | **Recommended first fix: `reinforce_gain` 25 -> 10.** This is an existing Config field. It is not on the whitelist, so the PO must approve it. | It hits only the arbitrage. Conservative and aggressive_v4 never hold an office, so their stats must stay bit-identical. political_v2 reinforces only in emergencies (est. ~0 effect). After the change, one Reinforce (5000 plus 1 AP) buys exactly one quarter of decay, which is dearer than any retainer (2310, 3850 or 4620). |
| D3 | **Leave borrowing, interest, LTV, heat weight, synergy, seat multipliers and DOJ alone.** | Borrowing is not the difference: political_v2 also borrows the C2 shortfall, and the -12% borrowing ablation compares against no borrowing at all. The exploit holds the same C1+C2 footprint as political_v2, so footprint knobs move both equally. Heat knobs hit Aggressive hardest (section 3). |
| D4 | **political_v3 must be legible.** It is a small rule set a human could state, chosen from a constrained "natural" grid (FX3). It is not the opaque genome. | The role reference defines "natural play". If the exploit genome itself became the reference, RED would vanish by definition (circularity, risk R1). |
| D5 | **Keep political_v2 frozen.** Report it as "novice Political" (informational). | Old reports must still reproduce (PO decision 3 pattern). It also gives an absolute anchor for the skill gap. |
| D6 | **BR02 runs on the candidate config before defaults are adopted.** It is warm-started with the BR01 finalists. | Best responses move when knobs move (best-response plan section 9). A full run costs about 10 minutes, so warm start plus a full search is affordable. |

## 2. Diagnosis: why 3b5913dd18462c28 beats political_v2 by ~27%

### 2.1 What the genome actually does (decoded from `winners.json` against `genome.GRIDS`; code facts)

- **Firms.** Targets C2, C3, C4, but `last_buy_q` = 2 and the C3/C4 slots open in Q11, so **only C2 is ever bought**. The extra-takeovers and seat-3 ablations both give 0. The player starts with C1 (`state.py`), so the footprint is C1+C2. That is the same as political_v2 (`ctrl_end` 1.83 because of the 15.4% divestitures).
- **Offices.** Senate only (`office_plan` (2,)). `retainer_mask` = 3 means bits 0 and 1, the Regulator and AG. **Senate is bit 2, so its retainer is never paid** (`policy._retainer_candidates`: `(mask >> o) & 1`). Senate loyalty is held up by Reinforce below 80 (2.57 uses per run, measured). Audit and Quash genes are dead code: Regulator and AG are never captured.
- **Lobby.** 2000 per AP until Q8. `lobby_di(2000)` = isqrt(45) = 6 Influence, or 333 per point. For comparison, 10000 gives 15 (667 per point) and 20000 gives 21 (952 per point).
- **Subsidy.** Used at Heat <= 65 from Q9, 1.97 uses per run (measured), worth +24k cash.
- **Events.** Priced key: cash + 1000 x (Influence + Loyalty) - 200 x Heat.
- **Stances.** Pred/Goug/... but the cap at Heat 30 forces Standard most of the time. **The stance ablation *raises* the median by 5461** (measured), so stances are noise, not the exploit.
- **Debt.** Shortfall borrow for C2 at 80% LTV use, repaid from Q1 (final debt 0).

### 2.2 Per-quarter economics of the Senate line (est.; R_t = 100000 x 1.02^q, C1+C2 controlled share about 40%)

| Item | Value |
|---|---|
| Senate passive +500 bp on controlled firms | Profit +2250/q at Q6 and +2540/q at Q12. Cash at 2/3 is about +1500-1700/q |
| Same +500 bp **capitalised at Q12** (V = 12 x PiBar, equity 2/3) | About **+20k score once**, if Senate is held through the Q11 and Q12 settlements |
| Tenure | +2000/q |
| Upkeep by retainer | -4620/q |
| Upkeep by Reinforce (5000 for +25 Loyalty = 2.5 quarters of decay) | **-2000/q** plus 1 AP every ~2.5 quarters |
| Subsidy | +12000 x 2 for +30 Heat. Political cools 4/q from a low base (floor 0), so little of that Heat reaches the Q12 score at 200 per point |
| Lobby to 55 Influence at 2000 per lobby | About -15k |

Senate held for about 8 quarters (Q5-Q12) is worth (est.):

- **with Reinforce upkeep:** 16k tenure + 12k cash + 20k terminal + 24k subsidy - 13k reinforce - 15k lobby - 2k heat, about **+43k**;
- **with retainer upkeep:** about **+19k**.

The difference is **about 24k, or 14-15% of 165k**. That matches the measured ablations: offices -29.6k, reinforce -26.0k. **The retainer is a trap option.** Reinforce is 2.3x cheaper per quarter for the Senate, and the cap of 100 lets the player bank three quarters of decay.

### 2.3 Where the other ~13% comes from: political_v2 is a weak reference (code facts and one measurement)

1. **Event key.** `key_political` ranks Influence+Loyalty first and Heat second. It therefore turns down card 6 A (+6000 cash for 8 Heat), card 10 A (+8000 for 5 Heat) and card 1 B (save 4000 for 10 Heat). That is about +18k cash for about 23 Heat, and for a low-Heat player that Heat mostly cools away. *Measured:* probe H9 (political_v2 + priced events) has a median of **146285 vs 128692 on seeds 1-200 (+13.7%)** (best-response plan progress log, BR3).
2. **Lobbying.** It lobbies all free cash, split into two lobbies per quarter, until the Regulator and Senate are both held (`bots.political_actions`, v2 branch). That costs about 950 per Influence point instead of 333.
3. **Regulator retainer.** It pays 2310/q against 2000 tenure. The Regulator's extra cooling is wasted when Heat is already near 0.
4. **Debt.** It never repays (`political_finance` has no repay), so it pays 4%/q interest on the C2 shortfall while holding idle cash.
5. **Subsidy.** It uses Subsidy only at Heat <= 35.

**Common thread (design-level, not a bug).** A low-Heat player has unused cooling headroom: 4 points per quarter that the floor at 0 would otherwise waste. The game sells that headroom for cash at about 400-1600 per Heat point through Subsidy and cards 1, 6 and 10, while the score charges only 200 per point and only for Heat still present at Q12. This is "political cover" and it fits the Political fantasy, so it should stay and political_v3 should use it.

### 2.4 Attribution (est.; overlapping; FX0 E1 measures it)

The gap on train seeds is 165316 - 128692 = 36.6k. Estimated contributions:

| Source | Contribution | Status |
|---|---|---|
| Event pricing | about +17.6k | measured as H9 |
| Senate upkeep arbitrage | about +24k | est. |
| Cheaper lobbying, no Regulator retainer, repay | about +5-10k | est. |
| Stances | -5.5k | measured |

The parts overlap, because political_v2 also earns tenure on two offices. Leverage is not differential. The high-variance finalist dfbbc2a (no offices) depends on borrowing and **late Gouge on every controlled firm from Q11** (stance ablation -23.8k): that is a Q12 valuation snap. It is an Aggressive-style line and shows that **aggressive_v4 is also a weak reference** (AMB-4 fired).

## 3. Candidate fixes, ranked

The columns are predicted effects on the BR01 genomes as played (fixed genome), the role bots, and the ladder. All predictions are **to measure** in FX0 E2/E3. "Must not change" is checked bit-exactly.

| Rank | Fix | Kind | 3b59 / c19ee median | P_v2 | C, A_v4 | Ladder | Must not change |
|---|---|---|---|---|---|---|---|
| 1 | `reinforce_gain` 25 -> 10 | non-list field (PO) | -10 to -15% as played. The best response re-optimises to paying the retainer, about -24k vs now, so about 140-145k | about 0 (it reinforces only when Loyalty < 60) | identical (no offices) | Keeps offices worth about +19k, so the Political fantasy stays | C and A_v4 records identical on 1-200. SPEC_V2 pinned at 25. Default unchanged until FX6 |
| 1-alt | `reinforce_cost` 5000 -> 12000 | non-list (PO) | similar. 12000 / 2.5 = 4800/q, close to the Senate retainer | about 0 | identical | same | same |
| 2 | `political_v3` as P role | bot (PO decision 3 pattern) | n/a | n/a | n/a | P median about 140-150k (est.). C/P about 63-68%, inside 50-80% | frozen bots' seed-1 hashes |
| 3 | `aggressive_v5` as A role (only if FX4 fails M3(ii) or M4 for A) | bot (PO) | n/a | n/a | n/a | dfbbc2a shows the economy already gives Aggressive a 219k max, 193k P90 and 2% loss | frozen bots |
| 4 (fallback) | `loyalty_start` 70 -> 60 | non-list (PO) | Targets the "late Senate, no upkeep, Q12 snap" line that BR02 may find (section 7, R3) | P_v2 small (it pays retainers) | identical | - | as rank 1 |
| 5 (fallback) | `subsidy_cash` 12000 -> 8000 | non-list (PO) | about -8k | negative too | identical | Weakens the Political fantasy | only if the BR02 Subsidy ablation is >= 10% against political_v3 |
| rejected | `retainer` cut (whitelisted) | - | Rises: the exploit switches to the cheap retainer and saves AP | +6.5% (r01 screen: 146551 vs 137606) | 0 | Widens nothing it should | - |
| rejected | `interest_bp`, `interest_hot_bp`, `ltv_bp` | - | Falls, but borrowing is shared | falls | **A_v4 falls most** (leverage-driven), so RED-4 gets worse | - | - |
| rejected | `heat_score_weight` up | - | Small: Political Heat has cooled by Q12 | small | **A_v4 hit hardest** (end Heat 40-70) | Breaks M3 | - |
| rejected | `synergy_bp`, `conglomerate_bp`, seat multipliers, `monopoly_slope`, `doj_slope_bp`, `mod_predatory_bp` | - | Same footprint as P_v2, max Heat 70, stance ablation about 0, so these move P and the exploit together or only touch A | - | - | - | - |

## 4. Role reference: promote or nerf (decision)

**Decision: promote a *natural* `political_v3`. Do not make the exploit genome the reference, and do not nerf the economy down to political_v2.** The PO must approve this (section 8, PO-2).

The reasons follow from the player fantasy in spec 1 and 9.4: the shadow owner buys seats, captures offices and manages Heat, and "engaging with the game pays but safe play is not a trap".

- What the exploit does is the Political fantasy played well: hold the Senate, use its powers, spend political cover for cash, lobby frugally, clear debt. A competent human will find all of that, and that is good design. Only the Reinforce-over-retainer trick is unnatural: it makes a UI toggle a trap. Fix it as a bug (rank 1).
- Nerfing until a competent player scores about 129k would mean cutting Senate, Subsidy and event cash. political_v2 relies on the same sources, so natural play would fall (est.) to about 110-120k. C/P would then sit at 80-86% and M1(iii) fails: the safe line becomes nearly as good as engaging, which is the exact problem M1(iii) exists to stop.
- M1-M6 *wording* stays unchanged. Only the P slot moves to `political_v3`, plus the A slot to `aggressive_v5` if FX4 needs it. RED/AMBER thresholds are then judged against political_v3. political_v2 is still reported as an informational "novice Political" row so the skill ceiling stays visible (section 8, Q1).

## 5. Milestones

Run all commands from `/Users/thaariq/Documents/gamefy app`. `PY=/usr/local/bin/python3`. The full suite is `cd tools/mve_ref && MVE_PROP_GAMES=300 $PY -m pytest -q`. `$S` is the session scratchpad. Ownership: `runner` for FX0/FX4/FX5 runs, `implementer` for FX2/FX3/FX6, the PO at the FX1 and FX6 gates, and one `reviewer` (Opus) at FX5.

### FX0: Diagnostics (no repo change)
- **In scope:** running the Appendix A scripts. Outputs go to the scratchpad. Numbers are pasted into sections 2.4 and 3 of this file.
- **Out of scope:** every source file, config, report directory and test.
- **Acceptance:**
  1. E0: genome 3b5913dd18462c28 on seeds 1-200 at the defaults prints median **165316**, P10 139832, P90 172449. That is the report value and must match exactly.
  2. E1 (attribution ladder) prints median/P10/P90 for each of the 9 genomes.
  3. E2 (knob screen) prints median/P10/P90/max/surv for 6 genomes x 9 configs. With `reinforce_gain=10`, the CONSERVATIVE and AGGRESSIVE_V4 rows equal the default rows exactly.
  4. **Gate for rank 1:** with `reinforce_gain=10`, both 3b59 and c19ee lose >= 8% of median (as played), and P_v2's median moves <= 2%. If this fails, stop and go back to the planner with the E1 table. Do not stack knobs.
  5. E3: `$PY tools/mve_ref/montecarlo.py --seeds 1-200 --knob reinforce_gain=10 --allow-nonlist --out $S/fx-rg10` exits 0. Record the M1-M6 counts.

### FX1: PO gate
The PO approves PO-1 (fix variant and whitelisting), PO-2 (promote political_v3) and PO-4 (refs move to v3). Record this as PO decision 14 in `docs/plutocracy-engine-plan.md` and PLAN.md.

### FX2: Harness support (defaults unchanged)
- **In scope:**
  - `tools/mve_ref/montecarlo.py`: add `reinforce_gain` (range 5-25) and `reinforce_cost` (range 1000-20000) to `KNOB_RANGES`.
  - `bestresponse/evaluate.py` and `bestresponse/search.py`: a `--knob name=value` flag (repeatable) that reuses `montecarlo.build_config`, with the cfg hash already in provenance.
  - `search.py`: `--warm FILE` adds the finalists in FILE to stage A.
  - `search.py` and `classify.py`: a `--roles C,P,A` flag that takes preset names (default `CONSERVATIVE,POLITICAL_V2,AGGRESSIVE_V4`).
  - New tests in `tests/test_bestresponse.py` and `tests/test_montecarlo.py`.
- **Out of scope:** `config.py` defaults, `engine.py`, `offices.py`, `settlement.py`, `heat.py`, `bots.py`, `genome.py` grids and presets, golden files, existing reports.
- **Acceptance:**
  1. The full suite passes (previous count plus new tests).
  2. `$PY tools/mve_ref/montecarlo.py --seeds 1-1000 --out $S/r09-check` gives a `report.json` whose stats and verdicts equal `tools/mve_ref/reports/r09-new-defaults/report.json`. Check with a json diff of `stats` and `verdicts`, which must be empty.
  3. `$PY tools/mve_ref/bestresponse/evaluate.py --genome tools/mve_ref/reports/br01/winners.json#max_median --seeds 1001-1500` reproduces median 164632, P10 142530, P90 173287. Adding `--knob reinforce_gain=25` gives the same numbers.
  4. `search.py --smoke --out $S/sm1` with no new flags is byte-identical (`cmp` on report.json and winners.json) to a smoke run on the pre-change code. `--smoke --warm tools/mve_ref/reports/br01/winners.json` lists the 3 BR01 finalists in the stage-A trace.

### FX3: political_v3 (and aggressive_v5 only if FX4 needs it)
- **In scope:**
  - `bestresponse/genome.py`: a new preset `POLITICAL_V3`. Grids and the gene snapshot stay unchanged.
  - `bots.py`: a new bot `political_v3`. Use a hand-written scripted bot reproduced bit-exactly by the preset, the same pattern as POLITICAL_V2. A lazy import of `policy.make_bot` is an alternative only if it avoids the bots->policy->bots import cycle.
  - `report.py` bot lists (`DISPLAY_ORDER`, `FULL_ORDER`; `--bots all` unchanged).
  - Tests.
- **Selection protocol (natural family; at most 16 genomes; seeds 1-200; cfg `reinforce_gain=10`).** Base: `from_values(POLITICAL_V2, event_rule=3, heat_price=200, inf_price=1000, repay_from_q=1, retainer_mask=7, reinforce_below=60)`. Vary:
  - `office_plan` in {"V2", (2,), (2,0)};
  - `lobby_mode` in {2000, "SPLIT"} with `lobby_pre_ctrl_cap` 0 for 2000;
  - `subsidy_heat_max`/`subsidy_from_q` in {35/1, 65/9}.

  Fixed constraints: Standard stances, retainers on every held office, no Audit, Quash as in V2. Pick the max train median, then report validate 1001-1500 (informational). Every rule must be statable in one sentence in Appendix A of the spec.
- **Out of scope:** frozen bots, engine, config defaults, goldens.
- **Acceptance:**
  1. `pytest -k "preset"` covers the POLITICAL_V3 preset against the `political_v3` bot: equal `state_hash` on seeds 1-20.
  2. The frozen bots' seed-1 hashes are unchanged, and the full suite passes.
  3. `$PY tools/mve_ref/montecarlo.py --seeds 1-200 --bots conservative,political_v2,political_v3,aggressive_v4,sentinel_e,sentinel_f --main conservative,political_v3,aggressive_v4 --knob reinforce_gain=10 --allow-nonlist --out $S/fx3` exits 0, and **political_v3 median >= 105% of political_v2**. If not, v3 is not a real upgrade: go to the planner.
- **aggressive_v5 (FX3b, PO-3 needed).** A natural rule derived from dfbbc2a: C2 and C3 from Q1, borrow the full shortfall, Standard, all controlled firms Gouge from Q11, political events, PR at 55. Its acceptance mirrors items 1-3, with `--main conservative,political_v3,aggressive_v5`.

### FX4: Counted tuning round under the candidate config
- **In scope:** runs and a `TUNING_LOG.md` entry only.
- **Out of scope:** all code.
- **Acceptance:**
  1. `$PY tools/mve_ref/montecarlo.py --seeds 1-1000 --main conservative,political_v3,aggressive_v4 --bots full --knob reinforce_gain=10 --allow-nonlist --out tools/mve_ref/reports/r10-rg10` gives M1-M6 all PASS.
  2. The same on `--seeds 1001-2000` (out `r11-rg10-heldout`) gives all PASS.
  3. The log lists thin margins (< 3 pp or < 10 seeds). Expected weak rows: M3(ii) "A max highest" and M4(iii) "A top score >= 5%". If either fails, run FX3b and repeat FX4 with aggressive_v5. That is one repeat only.

### FX5: BR02 (best response on the candidate config)
- **Command:** `$PY tools/mve_ref/bestresponse/search.py --out tools/mve_ref/reports/br02 --knob reinforce_gain=10 --warm tools/mve_ref/reports/br01/winners.json --roles CONSERVATIVE,POLITICAL_V3,AGGRESSIVE_V4` (use `AGGRESSIVE_V5` if FX3b ran). Takes about 10 minutes.
- **Acceptance:**
  1. It exits 0 and the verdict line is not RED and not INCONCLUSIVE. Concretely, the max_median winner's validate median is < 110% of political_v3, and RED-2/3/4 do not fire.
  2. The replay check passes (evaluate `--genome br02/winners.json#max_median --knob reinforce_gain=10` equals report.json).
  3. The report states the ratio of the BR best median to **political_v2** (skill gap, informational).
  4. `/proj-review`: runner, then the reviewer gets this plan, the FX2-FX3 diff, the test summary and `br02/report.md`.
  5. AMBER items go to the PO as findings, not as automatic tuning.

### FX6: Adopt (PO decision)
- **In scope:**
  - `config.py`: default `reinforce_gain=10`, with `SPEC_V2` pinning `reinforce_gain=25` explicitly. Without that pin, the default leaks into SPEC_V2 and the spec-pinned tests change.
  - `report.DEFAULT_MAIN` set to the new trio.
  - Goldens regenerated (generated twice, byte-identical), with the `golden_spec_v2/` set unchanged.
  - Spec v2.2 amendments: 6.7 Reinforce, 9.4 roles, 9.5, App A.
  - `TUNING_LOG.md` and PLAN.md.
- **Out of scope:** any other knob.
- **Acceptance:**
  1. The full suite passes.
  2. `montecarlo.py --seeds 1-1000 --out tools/mve_ref/reports/r12-defaults` (no knob) has stats and verdicts equal to r10 (json diff empty).
  3. Replaying `br02/winners.json#max_median` with no knob equals BR02.
  4. `test_golden` passes on both golden sets.

## 6. Stop rule

- One economy change per iteration. **At most two best-response re-runs (BR02, BR03).** Between them, add at most one fallback from section 3 (rank 4 or 5), picked by the BR02 ablation table.
- Stop and return to the planner, without stacking knobs, if:
  - the FX0 gate item 4 fails;
  - FX3's political_v3 is < 105% of political_v2;
  - FX4 fails after the single FX3b repeat.
- **If BR03 is still RED, stop.** The PO then chooses between (a) accepting it with explicit spec wording ("skill ceiling about X% above the Political reference") and (b) an office redesign, for example retainer-only upkeep or Senate passive excluded from the Q12 valuation.
- Never tune lambda, and never tune to M6. Opus budget: this plan, plus one review at FX5.

## 7. Risks

| # | Risk | Mitigation |
|---|---|---|
| R1 | **Circularity.** Judging RED against a stronger P hides exploits. | political_v3 comes from a constrained natural grid, not the exploit. The political_v2 skill-gap row is always reported. |
| R2 | **The Aggressive ladder breaks.** A stronger P likely pushes aggressive_v4 below 5% top-score share and below P's max (M3(ii), M4(iii)). RED-4 compares against A's max, so the problem lands there. | FX3b aggressive_v5. dfbbc2a shows the ceiling exists (max 219k), but its P10 of 90160 is only 565 below C's 90725, so M3(iii) is razor-thin. |
| R3 | **Next exploit after rank 1: "late Senate, no upkeep".** Capture the Senate at about Q10 and pay nothing. Loyalty goes 70, 60, 50, and the office is lost only after the Q12 settlement, so the player still gets the +20k terminal snap and +24k subsidy. | Prepared fallback: rank 4 (`loyalty_start` 60). |
| R4 | The predictions in sections 2-3 are hand calculations, and no run was made in this session. | The FX0 gate runs before any code change. |
| R5 | Adding a bot to `--bots full` changes default report.json. | FX2/FX6 acceptance compares stats and verdicts, not bytes, against r09 and r10. |
| R6 | M5 loses teeth once P is about 145k (sentinel_f 131k against a cap of about 160k). | Best response (BR02) is the guard from now on. Note it in spec 9.5. |
| R7 | aggressive_v5's late Gouge is itself a Q12 snap. | PO question Q2. |

## 8. Open questions and PO decisions needed

- **PO-1.** The rank-1 fix: (a) `reinforce_gain` 10 (recommended: one Reinforce cancels exactly one missed retainer or one counter-lobby hit, which reads cleanly in the UI), (b) `reinforce_cost` 12000, or (c) a rule saying Reinforce is allowed only while the retainer is paid (more code; not recommended). Also: whitelisting the field.
- **PO-2.** Promote `political_v3` to the P role (recommended), against nerfing the economy to political_v2 (not recommended; section 4). political_v2 stays as a frozen novice row.
- **PO-3.** `aggressive_v5` if FX4 needs it.
- **PO-4.** Classifier refs move to the new trio. Add an informational "BR best / political_v2" skill-gap row.
- **PO-5.** Adopt the defaults (FX6) after BR02 is non-RED.
- **Q1.** Should the skill gap have a limit? Options: none; informational (recommended for now); AMBER at > 125% of political_v2.
- **Q2.** Is a late Gouge squeeze (Q11-Q12) on-fantasy ("squeeze before exit") or a Q12 snap to close? Options: (a) accept it as the Aggressive endgame (recommended for the MVE; it is visible and costs Heat); (b) value final equity at max(Fund, V) smoothed over 4 quarters, which is a rule change that touches every score.
- **Q3.** Confirm that cash-for-Heat (Subsidy, cards 1, 6 and 10) is intended Political "cover" (recommended: yes; political_v3 uses it).

## Appendix A. Experiment commands (FX0; about 1 s per 200-seed evaluation on 8 CPUs)

`evaluate.py` has no `--knob` flag yet (FX2 adds one), so FX0 uses the library. `$S` is the scratchpad.

```
cd "/Users/thaariq/Documents/gamefy app/tools/mve_ref" && /usr/local/bin/python3 - <<'EOF'
import json, sys
sys.path.insert(0, '.')
from montecarlo import build_config
from bestresponse import evaluate as E, genome as G
W = {f["genome_id"]: tuple(f["genome"]) for f in json.load(open("reports/br01/winners.json"))["finalists"]}
X = W["3b5913dd18462c28"]
P2 = G.POLITICAL_V2
L1 = G.from_values(P2, event_rule=3, heat_price=200, inf_price=1000)
L2 = G.from_values(L1, lobby_mode=2000, lobby_pre_ctrl_cap=0)
L3 = G.from_values(L2, repay_from_q=1)
L4 = G.from_values(L3, subsidy_heat_max=65, subsidy_from_q=9)
L5 = G.from_values(L4, office_plan=(2,))
L6 = G.from_values(L5, retainer_mask=3, reinforce_below=80)
E1 = {"P2": P2, "L1_events": L1, "L2_lobby2000": L2, "L3_repay": L3, "L4_subsidy65": L4,
      "L5_senate_only": L5, "L6_reinforce_no_retainer": L6,
      "X_pay_senate_retainer": G.from_values(X, retainer_mask=7),
      "X_retainer_reinf60": G.from_values(X, retainer_mask=7, reinforce_below=60),
      "X_political_events": G.from_values(X, event_rule=1)}
E2G = {"X": X, "c19ee": W["c19ee0e981aec7b6"], "dfbbc": W["dfbbc2a4adfef001"],
       "C": G.CONSERVATIVE, "P2": P2, "A4": G.AGGRESSIVE_V4}
KN = [[], ["reinforce_gain=10"], ["reinforce_cost=12000"], ["reinforce_gain=15"], ["retainer=2310,3850,2000"],
      ["subsidy_cash=8000"], ["loyalty_start=60"], ["interest_bp=600"], ["heat_score_weight=500"]]
seeds = list(range(1, 201))
def row(tag, k, g, cfg):
    s = E.stats(E.evaluate(g, seeds, jobs=0, cfg=cfg))
    print(tag, ",".join(k) or "default", s["median"], s["p10"], s["p90"], s["max"], s["surv_bp"], flush=True)
cfg0, _ = build_config([], allow_nonlist=True)
for n, g in E1.items(): row("E1 " + n, [], g, cfg0)
for k in KN:
    cfg, _ = build_config(k, allow_nonlist=True)
    for n, g in E2G.items(): row("E2 " + n, k, g, cfg)
EOF
```

(The stats keys are those printed in report.md: `median`, `p10`, `p90`, `max`, `surv_bp`. If a key name differs, print `sorted(s)` once.) E3 runs the role trio on each surviving candidate:

```
/usr/local/bin/python3 tools/mve_ref/montecarlo.py --seeds 1-200 --knob reinforce_gain=10 --allow-nonlist --out $S/fx-rg10
```

## FX0 results (measured 2026-12-03; no repo change; outputs in the session scratchpad `fx0/`)

Seeds 1-200 unless stated. "X" = 3b5913dd18462c28. Medians; P_v2 = political_v2 (bot and genome agree on 1-200).

**E0.** X at defaults: 165316 / 139832 / 172449 (median/P10/P90). Matches the report exactly.

**E1 attribution ladder (defaults; median).** P2 128692 -> +events (priced key) 144202 (+15510) -> +lobby 2000 152102 (+7900) -> +repay from Q1 158545 (+6443) -> +subsidy65 158545 (0) -> +Senate only 162475 (+3930) -> +retainer_mask 3 with Reinforce below 80 170134 (+7659). X 165316. Ablations of X: pay the Senate retainer 151285 (-14031, -8.5%); retainer plus reinforce_below 60 156285 (-9031); political events 153298 (-12018).

**Candidate fixes (fixed genome as played; median / P10 / P90 on 1-200; vs P_v2 on the same config).**

| Config | X | c19ee | P_v2 | X / P_v2 | c19ee / P_v2 | C, A_v4 bit-identical |
|---|---|---|---|---|---|---|
| default | 165316 / 139832 / 172449 | 160323 | 128692 / 115900 / 137666 | 1.285 | 1.246 | n/a |
| reinforce_gain=10 | 149608 / 124889 / 156920 (-9.5%) | 143215 (-10.7%) | 128692 / 115900 / 137330 (0.0%) | 1.162 | 1.113 | yes |
| reinforce_cost=12000 | 146397 / 123907 / 156939 (-11.4%) | 139119 (-13.2%) | 123478 / 111069 / 131997 (-4.1%) | 1.186 | 1.127 | yes |
| reinforce_gain=15 | 157132 (-4.9%) | 152677 (-4.8%) | 128692 (0.0%) | 1.221 | 1.186 | yes |
| loyalty_start=60 | 162132 / 137409 / 170042 (-1.9%) | 158197 (-1.3%) | 101686 / 84339 / 124125 (-21.0%) | 1.594 | 1.556 | yes |
| subsidy_cash=8000 | 157316 / 131832 / 164449 (-4.8%) | 152323 (-5.0%) | 122509 / 112833 / 129666 (-4.8%) | 1.284 | 1.243 | yes |
| gain=10 + loyalty_start=60 | 144716 (-12.5%) | 138099 | 101686 (-21.0%) | 1.423 | 1.358 | yes |

Finalist check, seeds 1001-1500 (X / c19ee / P_v2 medians): default 164632 / 159569 / 129296; gain=10 149447 (-9.2%) / 142102 (-10.9%) / 128845 (-0.3%); cost=12000 146289 (-11.1%) / 138852 (-13.0%) / 123129 (-4.8%); loyalty_start=60 162227 / 156875 / 100499 (-22.3%); subsidy_cash=8000 156658 / 151569 / 122833 (-5.0%). X / P_v2 on 1001-1500: 1.273 default, 1.160 gain=10, 1.188 cost=12000.

Role bots (conservative / political_v2 / aggressive_v4 via montecarlo.py, both seed sets): for every candidate (gain=10, cost=12000, loyalty_start=60, subsidy_cash=8000) the `stats` dicts of conservative and aggressive_v4 are **identical** to default (C median 95064 / A_v4 96559 on 1-200; 94767 / 97654 on 1001-1500). political_v2 median on 1-200: default 128692, gain=10 128692 (P90 137666 -> 137330), cost=12000 123478, loyalty_start=60 101686, subsidy_cash=8000 122509. C/P ratio: 73.9% default, 73.9% gain=10, 77.0% cost=12000, **93.5% loyalty_start=60 (breaks M1(iii) <= 80%)**, 77.6% subsidy_cash=8000.

**E3.** `montecarlo.py --seeds 1-200 --knob reinforce_gain=10 --allow-nonlist`: exit 0, M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4, all PASS (sentinel_f 129759 vs 128692: 100.8%, a margin of 9% against the 110% cap).

**Gate (rank 1, reinforce_gain=10): PASS.** X -9.5% (>= 8), c19ee -10.7% (>= 8), P_v2 median 0.0% (<= 2). Confirmed on 1001-1500 (X -9.2%, c19ee -10.9%, P_v2 -0.3%). C and A_v4 bit-identical. The gate is narrow on X (1.5 pp above the limit).

**Predictions that were wrong or off.**
- Arbitrage size: est. about 24k (14-15%); measured 14.0k (-8.5%) by paying the retainer, 7.7k on the ladder step. The plan overestimated it by about 10k.
- Event pricing: est. +17.6k; ladder +15.5k (as a first step).
- Lobby, repay and Subsidy (est. 5-10k together): ladder +14.3k (lobby 7.9k, repay 6.4k, subsidy 0), about 4-9k above the estimate. Section 2.3 is right that most of the gap comes from political_v2 being weak.
- "Best response re-optimises to about 140-145k under the fix": too low. A natural Senate-only line that pays the retainer (events, lobby 2000, repay, subsidy65) scores 162475 under gain=10 and under cost=12000 (+26% over P_v2), because it never touches Reinforce, and L6 with Reinforce under gain=10 is 155821 (cost=12000: 152335). The floor for BR02 is therefore about 162k, not 140-145k. The fix removes the Reinforce trick (X -9.5%) but does not close the gap to political_v2 (X stays at 1.16x, the clean line at 1.26x). The remaining gap must be closed by political_v3 (rank 2), as D1 intends.
- Rank 4, `loyalty_start` 60: "P_v2 small" is wrong. It costs P_v2 -21% (loyalty 60 hits its Senate/Regulator holds) and gives C/P 93.5% (M1(iii) fail). It barely touches X (-1.9%). Reject it.
- Rank 5, `subsidy_cash` 8000: about -5% on X (est. -8k, measured -8.0k, as predicted) but it also costs P_v2 -4.8%, so the ratio is unchanged (1.284). It does not help.
- `reinforce_cost=12000` (1-alt): P_v2 -4.1% / -4.8% (the plan said about 0). It misses the gate item on P_v2 (<= 2%). It is stronger on X and c19ee, but not clean.
- Prediction "exploit -10 to -15% as played": gain=10 gives -9.5% / -10.7%: at the bottom of the range.

**Recommendation.** Keep rank 1: `reinforce_gain=10` (only variant that passes the gate and leaves P_v2, C and A_v4 untouched). Do not use cost=12000, loyalty_start=60 or subsidy_cash=8000. Do not expect the fix alone to bring BR below about 160k: plan BR02 and political_v3 knowing the clean natural line is about 162k (+26% over political_v2), so political_v3 should target at least about 150-160k.

## Progress log (FX)

- 2026-12-03: FX0 done (see "FX0 results"). FX1 approved as PO decision 14 (engine plan section 18). FX2 and FX3 started by the implementer session. Note: reinforce_gain KNOB_RANGES set to 0-50 (PO decision 14: "e.g. 0-50"; plan text said 5-25) so the knob can be probed. Defaults unchanged (reinforce_gain stays 25 in config.py until FX6).
- 2026-12-03 FX2 DONE (harness support, defaults unchanged). Changes: `montecarlo.py` KNOB_RANGES gains `reinforce_gain` 0-50 (PO decision 14 whitelist range; the plan text said 5-25, 0-50 chosen so the knob can be probed both ways) and `reinforce_cost` 1000-20000. `bestresponse/evaluate.py`: repeatable `--knob name=value` (+ `--allow-nonlist`) through `montecarlo.build_config`; output now includes `cfg_hash` and `knobs`. `bestresponse/search.py`: `--knob`, `--allow-nonlist`, `--warm FILE` (finalists of a winners.json join stage A after the seeded draws), `--roles C,P,A` (preset names; default CONSERVATIVE,POLITICAL_V2,AGGRESSIVE_V4); the cfg is used for every evaluation, reference run, preset check and the provenance cfg hash; provenance gains `knobs`, `roles`, `warm_genomes` keys only when those flags are used (so the default output is byte-identical). `bestresponse/classify.py`: `roles` parameter on `classify`/`red_rows`/`amber_rows` plus `parse_roles`. classify.py has no CLI of its own, so `--roles` is exposed through search.py. With a non-default P role, political_v2 is still measured and the report adds a skill-gap line and `paired_vs_political_v2`. Acceptance: (2) `montecarlo.py --seeds 1-1000` equals r09-new-defaults entirely (json diff of stats and verdicts empty); (3) `evaluate.py --genome br01/winners.json#max_median --seeds 1001-1500` gives median 164632, P10 142530, P90 173287, identical with `--knob reinforce_gain=25` (same cfg hash 57c1c3e4320fbf84); under `reinforce_gain=10` it gives 149447 / 127285 / 156442; (4) smoke run is byte-identical to the pre-change run (report.json, winners.json, also report.md and trace.jsonl); `--smoke --warm br01/winners.json` puts all 7 finalists of that file in the stage-A trace (the plan said 3: the file lists 7 finalists, 3 of them being the objective winners 3b59/c19ee/dfbbc).
- 2026-12-03 FX3 selection (seeds 1-200, cfg reinforce_gain=10; base = V2 + event_rule 3, heat_price 200, inf_price 1000, repay_from_q 1, retainer_mask 7, reinforce_below 60; the plan's grid is 3 x 2 x 2 = 12 genomes, under the 16 cap). Median / P10 / P90 / max / surv_bp; plan, lobby, subsidy (heat max / from Q):

  | # | median | P10 | P90 | max | office_plan | lobby | subsidy heat max/from Q | genome id |
  |---|---|---|---|---|---|---|---|---|
  | 1 | 158545 | 151427 | 163775 | 167301 | V2 | 2000 | 35/1 | fb86777bc6ba84d4 |
  | 2 | 158545 | 151427 | 163775 | 167301 | V2 | 2000 | 65/9 | f8e37f91e066052d |
  | 3 | 151667 | 140503 | 159360 | 167766 | V2 | SPLIT | 35/1 | 50429d8f6ba4b870 |
  | 4 | 151470 | 140503 | 159360 | 167766 | V2 | SPLIT | 65/9 | 4fcfa12f51232652 |
  | 5 | 162475 | 155218 | 166901 | 169585 | (2,) | 2000 | 35/1 | b2eb72100ef5d05a |
  | 6 | 162475 | 155195 | 166901 | 169585 | (2,) | 2000 | 65/9 | 7375c1c344013e9f |
  | 7 | 157459 | 150706 | 164498 | 169687 | (2,) | SPLIT | 35/1 | 3eee37ce6def838c |
  | 8 | 157459 | 150706 | 164498 | 169687 | (2,) | SPLIT | 65/9 | 81a109323b1fff8e |
  | 9 | 157130 | 150085 | 162382 | 165864 | (2,0) | 2000 | 35/1 | 90b58aa37e34cc85 |
  | 10 | 157130 | 150085 | 162382 | 165864 | (2,0) | 2000 | 65/9 | 8a691b882c36fe41 |
  | 11 | 147827 | 139263 | 154961 | 160849 | (2,0) | SPLIT | 35/1 | 560fd348386ff90e |
  | 12 | 148074 | 139765 | 155505 | 162730 | (2,0) | SPLIT | 65/9 | d3158e711d41d67c |

  All 12 have surv_bp 10000. Winner: #5 (max train median 162475; #6 ties on the median but has the lower P10, and the Subsidy window never matters for it, so the plan's default 35/1 stays). Validate 1001-1500 under reinforce_gain=10 (informational): political_v3 median 161955 / P10 155903 / P90 167013 / max 170229 / surv 10000; political_v2 128845 / 116192 / 137092 / 144903 (v3 = 125.7% of v2).

- 2026-12-03 FX3 chosen political_v3 (genome #5, id b2eb72100ef5d05a; bot `bots.political_v3`, preset `genome.POLITICAL_V3`; the preset is held in `PRESETS_ALL`, not `PRESETS`, so BR01's stage A of 5 presets + 9 probes stays frozen). Rules, one sentence each (for the spec appendix):
  1. Takeover: take both seats of C2 (the second firm) from Q1, and re-buy after a divestiture.
  2. Finance: each quarter, borrow the exact shortfall needed to buy the missing C2 seats (plus the 3000 reserve) when it fits in D_max.
  3. Debt: from Q1 on, repay debt with every dollar above the 3000 reserve (keeping the price of any still-missing C2 seat), in any quarter that does not borrow.
  4. Offices: hold the Senate only (never Regulator or AG, so there is no Audit and no Quash).
  5. Lobby: while the Senate is unheld, lobby min(2000, cash - 3000 - price of the next C2 seat) per quarter once that is at least the minimum lobby, and capture the Senate as soon as Influence allows.
  6. Retainer: keep the retainer on for a held office whenever cash after paying it stays at or above 3000.
  7. Subsidy: use the Senate's Emergency Subsidy in every quarter in which Heat is at most 35.
  8. Reinforce: if cash after the cost stays at or above 3000, Reinforce the weakest held office whose Loyalty is below 60.
  9. Stance and PR: all firms stay on Standard stance and no PR Spin is bought.
  10. Events: pick the event option with the highest cash + 1000 x (Influence + Loyalty) - 200 x Heat (ties: lower Heat, more cash, option A).
  Action order within a quarter: capture, seat, lobby, Subsidy, Reinforce, then advance (quarter-AP permitting).
- 2026-12-03 FX3 acceptance (seeds 1-200, `--bots conservative,political_v2,political_v3,aggressive_v4,sentinel_e,sentinel_f --main conservative,political_v3,aggressive_v4 --knob reinforce_gain=10 --allow-nonlist`, exit 0; the M1-M6 verdict table is not produced for this bot subset, which lacks sentinels a-d): medians (median / P10 / P90 / max / surv_bp): conservative 95064 / 90729 / 97037 / 98375 / 10000; political_v2 128692 / 115900 / 137330 / 144867 / 10000; political_v3 162475 / 155218 / 166901 / 169585 / 10000; aggressive_v4 96559 / 73747 / 115277 / 155040 / 9400; sentinel_e 120890; sentinel_f 129759. **political_v3 / political_v2 = 126.25%** (>= 105%: PASS). Preset equals bot by state_hash on seeds 1-200 under reinforce_gain=10 (0 mismatches) and 1-20 under defaults and gain=10 in the test suite. `--bots full` now has 14 bots (political_v3 added to DISPLAY_ORDER and FULL_ORDER; `--bots all` unchanged).
- 2026-12-03 FX2 + FX3 test totals: full suite `cd tools/mve_ref && MVE_PROP_GAMES=300 python3 -m pytest -q` = 382 passed (371 before + 11 new; two existing tests changed only their bot count 13 -> 14 for `--bots full`: `test_bots_full_is_the_fourteen`, `test_cli_defaults_full_bots_and_v2_v4_main`). Frozen-bot seed-1 hashes (`test_r00_bots_frozen`) and both golden sets unchanged and passing. Next: FX4 (counted tuning round), not started. Note for FX4/FX6: because political_v3 joined FULL_ORDER, a no-flag `montecarlo.py --seeds 1-1000` now has 14 bots, so it no longer equals the stored r09-new-defaults report (stats of the original 13 bots are unchanged).
- 2026-12-03 FX3b started (aggressive_v5): implementing bot `aggressive_v5` + preset `AGGRESSIVE_V5` (C2 and C3 from Q1, borrow full shortfall within D_max, never repay, Standard Q1-Q10 then Gouge from Q11, political event rule, PR at Heat >= 55, no offices/retainers/audits as specified), then screen seeds 1-200 and the single FX4 repeat (r12-v5, r13-v5-heldout). Details and results follow in later entries.
- 2026-12-03 FX3b implemented (aggressive_v5; bot `bots.aggressive_v5`, preset `genome.AGGRESSIVE_V5` in `PRESETS_ALL`/`PRESET_BOT`, not `PRESETS`; DIAG_BOTS/DISPLAY_ORDER/FULL_ORDER, `--bots full` now 15, `--bots all` unchanged). Full suite 388 passed (382 + 6 new; the two count tests changed 14 -> 15 only). Rules: (1) Q1-Q11: take C2 then C3 (2 seats each), re-buying after a divestiture, when cash after the seat stays >= 3000. (2) Borrow the full shortfall for the target's missing seats (else one seat) within D_max, keeping 3000; never repay. (3) After Q11 no seat is bought. (4) Seat 3 of any controlled firm when Influence >= seat3_influence and the reserve holds. (5) Standard stances through Q10; from Q11 every controlled firm is set to Gouge. (6) Events: political_v3's priced rule (cash + 1000 x (Influence + Loyalty) - 200 x Heat). (7) PR Spin when current Heat >= 55 (once a quarter, keeping 3000). (8) No offices, lobbying, retainers, audits or Quash. Deviations from dfbbc2a4adfef001: PR at Heat >= 55 (dfbbc never buys PR); event rule = political_v3 priced rule (dfbbc uses key_political: Influence + Loyalty only); re-buy on (dfbbc re-buy off; no effect on seeds 1-200); retainer mask 1 dropped (no offices, so it is a no-op); same last-buy Q11, seat3 on, reserve 3000, borrow mode 1, never repay, Gouge from Q11.
- 2026-12-03 FX3b screen (seeds 1-200, reinforce_gain=10; median / P10 / P90 / max / surv_bp): aggressive_v5 122387 / 0 / 157404 / 208564 / 8600 (126.7% of aggressive_v4's 96559 median; P90 157404 < 175000 trigger, P10 0, 14% loss); dfbbc genome 152847 / 78223 / 190101 / 219602 / 9550; political_v3 162475 / 155218 / 166901 / 169585 / 10000. Ablation: swapping the event rule to dfbbc's key_political gives 158278 / 79785 / 190277 / 219602 / 9600 (matches dfbbc); removing PR makes it worse (112038 / 0 / 134705 / 212698 / 6950). The priced event rule is the cost. HELD before Task 3 (r12-v5 / r13-v5-heldout not run): the one FX4 repeat is not spent until the event-rule wording is resolved (brief says "political event choice" = dfbbc's, but "as political_v3's event rule" = priced).
- 2026-12-03 FX3b DECISION (coordinator): aggressive_v5 uses key_political (dfbbc2a's event_rule=1: choose events by Influence + Loyalty only, ties lower Heat, more cash, option A), not political_v3's priced rule. Rule 6 now reads: "choose events by the plain political rule, Influence + Loyalty only". Preset AGGRESSIVE_V5 has event_rule=1 and no heat/inf price; the only deviations from dfbbc2a4adfef001 are PR at Heat >= 55 (dfbbc has none), re-buy on (no effect), and the dropped no-op retainer mask. Re-screen seeds 1-200, reinforce_gain=10: aggressive_v5 158278 / 79785 / 190277 / 219602 / 9600 (median / P10 / P90 / max / surv_bp; 163.9% of aggressive_v4's median; P90 above 175000). Proceeding with the single FX4 repeat (r12-v5, r13-v5-heldout), which counts as a tuning round.
- 2026-12-03 FX4 repeat (aggressive_v5, key_political; counted tuning round): suite 388 passed after the event-rule change. r12-v5 (seeds 1-1000) and r13-v5-heldout (1001-2000): M1 4/4, M2 3/3, M4 4/4, M5 6/6, M6 4/4 in both; M3 6/7 in both. Failing row in both: M3 "Aggressive-role loss <= 20% and A P10 < C P10": A P10 91364 vs C 90794 (r12), 90907 vs 90549 (r13), loss 2.80% / 2.30%. r10's M3 max, M4 (both rows) and top-score failures are all fixed. Not a clean all-PASS; per the stop rule FX4 fails after the single FX3b repeat, so this goes back to the planner/PO. Details in tools/mve_ref/TUNING_LOG.md.
- 2026-12-03 FX6 DONE (PO decision 17, engine plan section 22): defaults adopted. `config.py` `reinforce_gain` 25 -> 10 with `SPEC_V2` pinning 25; `report.DEFAULT_MAIN` and `classify.DEFAULT_ROLES` / `DEFAULT_ROLE_PRESETS` -> conservative, political_v3, aggressive_v5 (both lists changed together). Tests re-pinned (test_tuned_defaults_and_spec_v2_preset now includes "reinforce_gain" in `changed`; fixtures that used the PO-12 trio pass it explicitly). Goldens: `golden/` regenerated twice, byte-identical to each other and to the stored set (0 of 600 files changed: no golden bot plays `reinforce`); `golden_spec_v2/` unchanged. INC-4: defaults run vs br00 references: conservative, aggressive_v4, sentinel_e/f identical; `political_v2` differs slightly (validate median 129296 -> 128845), so br00-ref-train and br00-ref-validate were regenerated under the new defaults. Acceptance 2 is met in the form r16-defaults (1-1000) = r14-bd and r17-defaults-heldout (1001-2000) = r15-bd-heldout (stats and verdicts identical; only the provenance knob line differs; r12-defaults/r10 in the original text are superseded by r14/r15 after PO decisions 15-16). Spec amended to v2.2. AMBER items left for the PO: AMB-3 breadth (offices ablation -24.6%, seat3 -17.9%), thin M2 margin (3.7% / 4.3%), exploit P90 within 1.1% of the RED-3 line. BR03 not run.
