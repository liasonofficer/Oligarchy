# Plutocracy MVE: Best-Response (Exploit-Search) Check, Build Plan

Status: PLAN (planner, 2026-12-03). No code is written by this document. Sources: spec v2.1 (`docs/plutocracy-mve-spec-v2.md` sections 6, 9.4, 9.5, 10, 11, Appendix A), `docs/plutocracy-engine-plan.md` sections 5-16, `tools/mve_ref/{engine,state,bots,randplay,montecarlo,report,heat,offices,config}.py`, `tools/mve_ref/TUNING_LOG.md`.

## 0. Goal

Find out whether a smarter, closed-loop policy than the scripted bots can:
1. **Dominate the ladder**: beat `political_v2` on median, P90, P10 and survival together.
2. **Score very high at near-zero risk**: exploit Heat/DOJ, retainers, offices, borrowing, stance timing, divestiture or margin-call timing.
3. **Make the Aggressive role pointless**: get Aggressive's ceiling without its downside.

The deliverable is a deterministic, integer-only search harness in `tools/mve_ref/bestresponse/`. It writes one report (`tools/mve_ref/reports/br01-search/`) that classifies every finding as RED, AMBER, GREEN or INCONCLUSIVE against numeric thresholds (section 6). The run must take at most about 2 hours of machine time. It changes **no** engine rule, config default, bot or existing report.

The scripted references come from spec 9.5 (r09, seeds 1-1000; they are re-measured on the plan's own seed sets in BR0):

| bot | mean | median | P10 | P90 | max | survival | divest |
|---|---:|---:|---:|---:|---:|---:|---:|
| conservative (C) | 94409 | 95027 | 90794 | 97080 | 99020 | 100% | 0% |
| political_v2 (P) | 127633 | 129223 | 116430 | 137453 | 146542 | 100% | 0% |
| aggressive_v4 (A) | 94376 | 98074 | 76181 | 115412 | 167169 | 95.0% | 84.6% |
| sentinel_f | 122079 | 131129 | 75979 | 150823 | 160506 | 99.7% | 51.4% |

## 1. Decisions made (with reasons)

| # | Decision | Reason |
|---|---|---|
| D1 | **The policy is a closed-loop parametric rule set (a "genome" of integer gene indices). It is not an open-loop action sequence.** | Games are deterministic given the seed. An open-loop sequence searched per seed is clairvoyant: it would learn each seed's DOJ rolls. A parametric rule must work across seeds, the way a human strategy does. |
| D2 | **Observation = full state minus hidden information.** The policy may not read `rng_state`, `seed`, `deck` or `deck_pos`. It may see the current card only, through `engine.current_card` and `bots.option_deltas`. This is enforced by a grep test. | `rng_state` makes the next DOJ roll exactly predictable, and `deck` reveals future cards. The UI shows neither, so a policy that reads them measures a cheat, not a strategy. This is open question Q1; the oracle variant is listed there. |
| D3 | **The policy plugs into the existing harness**: `policy.make_bot(genome)` returns a `bots.Bot`, and games run through the unmodified `bots.run_game`. | It reuses the candidate-list convention (the first non-rejected candidate is applied, so the final log never holds a rejected action). Seeds are paired with every existing bot, and no harness is duplicated. |
| D4 | **Exact presets anchor the family.** Genome presets must reproduce `conservative`, `sentinel_e`, `sentinel_f`, `aggressive_v4` and `political_v2` **bit-exactly** (same final `state_hash` on seeds 1-20). | (a) This proves the policy implementation is correct. (b) It guarantees the search starts at or above every known line, so a weak search cannot report a false GREEN. |
| D5 | **Staged search**: random screen, then confirm, then a (1+8) hill climb per objective, then a coordinate polish for max-median, then a held-out validation, then lever ablation. Integer-only, with SplitMix64 (`rng.py`) on a fixed search seed `0x42524F31` ("BRO1"). | Simple stdlib code that fits the budget. One evaluation yields all 5 objectives, so the screen is shared. Hill climbing on paired seeds (common random numbers) is low-variance. |
| D6 | **Seed sets**: screen 1-40, refine 1-100, train 1-200 (every selection decision), validate 1001-1500 (classification only). Selection code asserts that it never sees a seed above 200. | This follows the brief. Hold-out validation guards against the winner's curse (tuning opinion 1). |
| D7 | **Budget is counted in seed-games** (one game of one genome on one seed). The default total is 80,000 seed-games, scaled by the cost per game measured in BR0. There is also a hard wall-clock cap of 110 minutes, checked at stage boundaries. | Cost depends on the machine and on the policy (each trial reduce deep-copies the state). Counting seed-games makes the budget deterministic. The wall cap enforces the 2-hour limit. |
| D8 | **Statistics reuse `report.bot_stats` / `score_stats`**: integer nearest-rank percentiles, lower median, `tdiv` mean, lost runs scored min(0, S). | These are the exact definitions M1-M5 use, so ratios against the role bots are like for like. |
| D9 | **Classification is judged on validate stats (n = 500) against role-bot stats measured on the same 500 seeds** (BR0), not on the r09 numbers. | Paired, same-seed comparison. The r09 numbers in this document are approximate guides only. |
| D10 | **This milestone fixes nothing.** It reports findings and maps each one to candidate levers (section 9). Any knob change is a separate planner pass and tuning round under the existing protocol. | This keeps the measurement separate from the remedy and respects PO decision 7's constraints and the one-knob protocol. |
| D11 | **Opus budget**: this plan, plus one `/proj-review` after BR4. | CLAUDE.md: one plan and one review per milestone. BR0-BR5 together form one milestone. |

## 2. Open questions and ambiguities (options + recommendation)

- **Q1. Hidden information.** Options:
  - (a) Mask `rng_state` and `deck` (D2).
  - (b) Allow full state (a clairvoyant upper bound).
  - (c) Do (a), plus a later separate "oracle" diagnostic that measures save-scumming. The save format replays `seed + actions` (spec 4), so a player who saves in Finance and reloads after a bad DOJ roll is effectively an oracle.

  **Recommend (a) now and (c) as a follow-up.** Flag to the PO: suspend/resume at every phase makes DOJ save-scummable unless the roll is committed before Finance. That is a product question, not a tuning question.
- **Q2. "Max score subject to indicted + bankrupt <= 1%": which statistic?** Options are median or mean. **Recommend median**, with mean reported alongside. The median is the M2 headline metric.
- **Q3. Should RED thresholds become an acceptance target** (for example "M7: best-response median <= 1.10 x P median")? **Recommend not yet.** Report first; the PO decides after br01.
- **Q4. If a best-response winner is a better role bot** (for example a stronger Aggressive line that keeps its risk), should it replace `aggressive_v4`? **Recommend no change in this milestone.** Replacement would follow the PO decision 3 pattern: a new name, with old bots frozen.
- **Q5. Overlap of seed sets.** The default knobs were chosen on seeds 1-1000, and verdicts were confirmed on 1001-2000. The validate set 1001-1500 was never used for selection by this search, which is the property that matters here. Accept.
- **Q6. Is beating `political_v2` by a few percent a failure?** No. A best response always beats a fixed script somewhat. Only the section 6 RED thresholds count as balance failures. AMBER findings are for PO attention.

## 3. Policy parametrization (genome)

A genome is a tuple of **gene indices** (ints). Each gene has a fixed value grid, and `decode` maps indices to values. Mutation moves an index, so everything stays integer and bounded. Gene order and grids are frozen by a snapshot test, so any change is deliberate.

Notation: firms 0-3 = C1-C4, offices 0/1/2 = Regulator/AG/Senate. `reserve` replaces bots' `RESERVE`, so `can_spend(c)` means `cash - c >= reserve`. "Room" is `max(0, bp(d_max, ltv_use_bp) - debt)`.

### 3.1 Gene table (41 genes)

| # | gene | grid (index 0 first) | meaning |
|---|---|---|---|
| 1 | `targets` | 0:(), 1:(1,), 2:(1,2), 3:(1,3), 4:(2,), 5:(2,1), 6:(1,2,3), 7:(3,), 8:(1,3,2), 9:(2,3) | ordered takeover targets (seat 1, then 2) |
| 2-4 | `slot_q[0..2]` | 1..12 | earliest quarter for the k-th target |
| 5 | `last_buy_q` | 1..12 | no seat purchase of any kind after this quarter |
| 6 | `buy_heat_max` | 30,40,50,55,60,65,70,80,99 | skip a control seat (seat 2) if `heat + seat2Heat > value` (seat2Heat = 18 if the firm was ever divested, else 15) |
| 7 | `rebuy` | 0,1 | 0: skip firms with `ever_divested` (sentinel_f); 1: re-target them after the lock (political_v2) |
| 8 | `seat3_mode` | 0,1 | buy seat 3 of controlled firms (index order) when Influence >= 15 and `can_spend` |
| 9 | `minority` | 0,1 | the conservative rule: seat 1 of the cheapest firm with 0 seats when `cash >= price + 10000` |
| 10 | `reserve` | 0,1000,3000,5000,8000,12000 | cash floor for discretionary spends |
| 11 | `borrow_mode` | 0 never, 1 shortfall, 2 max | 1 = the sentinel_f / political rule (full missing-control shortfall, else one seat, only if it fits in Room); 2 = borrow all of Room every quarter |
| 12 | `ltv_use_bp` | 6000,7000,8000,9000,10000 | the fraction of D_max that Room uses (margin-call safety) |
| 13 | `repay_from_q` | 1,4,8,10,11,12,13 | from this quarter, repay `min(debt, cash - reserve - pendingSeatCost)` when positive and nothing was borrowed this quarter; 13 = never |
| 14-17 | `stance_early[c]` | 0 Std, 1 Pred, 2 Gouge | stance for controlled firm c before the switch |
| 18-21 | `stance_late[c]` | 0,1,2 | stance from `stance_switch_q` on |
| 22 | `stance_switch_q` | 1..13 | 13 = never switch |
| 23 | `stance_heat_cap` | 30,40,50,60,70,100 | all controlled firms go Standard while `heat >= cap` |
| 24 | `office_plan` | 0:(), 1:(0,), 2:(2,), 3:(0,2), 4:(0,1), 5:(1,), 6:(0,2,1), 7:(0,1,2), 8:(2,0), 9:(1,2), 10: "(0,2), plus AG when heat >= 55" (political_v2) | capture order |
| 25 | `lobby_mode` | 0 off, 2000, 5000, 10000, 20000, ALL, SPLIT | amount per Lobby. ALL = budget. SPLIT = `tdiv(budget,2)` if AP >= 2 else budget, and budget if below `lobby_min` (political_v2). Budget = `cash - reserve - hold` |
| 26 | `lobby_pre_ctrl_cap` | 0 none, 10000 | while a takeover target is still pending, amount = `min(cap, budget)` (political_v2) |
| 27 | `lobby_until_q` | 2,4,6,8,10,12 | no Lobby after this quarter |
| 28 | `lobby_hold_seat` | 0,1 | 1: `hold` = cost of the next pending takeover seat (political_v2); 0: hold = 0 |
| 29 | `retainer_mask` | 0..7 (bit o = office o) | retainer ON for a held office in the mask if cash after paying it and earlier ones stays >= reserve (`bots.retainer_actions` with a mask) |
| 30 | `reinforce_below` | 0 off, 50, 60, 70, 80 | Reinforce the lowest-Loyalty held office below the value if `can_spend(5000)` |
| 31 | `audit_mode` | 0 off, 1 next takeover target, 2 highest-share uncontrolled | Targeted Audit target |
| 32 | `audit_heat_max` | 20,30,40,50 | audit only while `heat <= value` |
| 33 | `quash_heat_min` | 40,50,55,60,70,101 | Quash when `heat >= value` and `can_spend(8000)`; 101 = never |
| 34 | `subsidy_heat_max` | -1 never, 20, 35, 50, 65 | Subsidy when `heat <= value` |
| 35 | `subsidy_from_q` | 1,6,9,11,12 | earliest quarter for Subsidy |
| 36 | `pr_heat_min` | 30,40,45,50,55,60,65,70,101 | PR when `metric >= value`, once per quarter, `can_spend(8000)`; 101 = never |
| 37 | `pr_heat_proj` | 0,1 | metric: 0 = current heat; 1 = projected heat after this quarter's Heat phase (`heat + monopoly_excess(S_ctrl) + stanceH - cooling`) |
| 38 | `event_rule` | 0 lowest-heat, 1 political, 2 aggressive, 3 priced | the first three are `bots.key_*`. Priced: key = `(d_cash + inf_price*(d_inf + d_loy) - heat_price*d_heat, -d_heat, d_cash, A)` |
| 39 | `heat_price` | 0,200,500,1000,2000,4000 | k per Heat point (priced rule only) |
| 40 | `inf_price` | 0,250,500,1000 | k per Influence or Loyalty point (priced rule only) |
| 41 | `ap_priority` | 0..3 (below) | order of the action groups |

Action groups and orders:
- P0 = PR, SEAT, CAPTURE, LOBBY, AUDIT, QUASH, SUBSIDY, REINFORCE. This is conservative and aggressive_v4.
- P1 = CAPTURE, SEAT, LOBBY, AUDIT, QUASH, SUBSIDY, REINFORCE, PR. This is political_v2.
- P2 = SEAT, PR, QUASH, CAPTURE, LOBBY, SUBSIDY, REINFORCE, AUDIT.
- P3 = QUASH, PR, SUBSIDY, CAPTURE, SEAT, REINFORCE, LOBBY, AUDIT (Heat first).

Search space: about 10^27 genomes, so only a search can explore it.

### 3.2 Phase procedures (`policy.py`; normative, so the presets come out exact)

- **Event:** the candidate order is `bots.event_candidates` with the gene's key. This reuses `option_deltas`.
- **Finance**, candidates in this order, ending with `endFinance`:
  1. `setStance` for each controlled firm whose stance differs from the wanted one. The wanted stance is `stance_late` if `q >= switch`, else `stance_early`, and Standard if `heat >= stance_heat_cap`.
  2. Retainer toggles, as gene 29 describes.
  3. A borrow (gene 11) for the current takeover target, with the target computed exactly as in SEAT below.
  4. A repay (gene 13).
- **Actions:** groups are emitted in `ap_priority` order, then `advance`. The harness re-calls `actions()` after every accepted action, so 2 AP are spent greedily.
  - SEAT, in this order:
    - (a) Takeover target t: the first firm in `targets` with `q >= slot_q[k]` that is not controlled (seats < 2), has `divest_lock == 0`, and passes `rebuy`. Requires `q <= last_buy_q`. If the next seat is seat 2, the `buy_heat_max` check applies. If `can_spend(seat_cost(t))`, emit `buySeat t`.
    - (b) Seat 3 of controlled firms (gene 8).
    - (c) Minority seat (gene 9).
  - CAPTURE: the next office in the plan that is not held, has cooldown 0, and has `influence >= cost`.
  - LOBBY: only while an office in the plan is unheld and `q <= lobby_until_q`. Amount per genes 25-28.
  - AUDIT, QUASH, SUBSIDY, PR, REINFORCE: per their genes, each guarded by "held, not used this quarter, under its cap".
- Allowed imports for the policy: `bots` helpers (`seat_cost`, `room`, `retainer_actions`, `option_deltas`, `key_*`, `event_candidates`, `Bot`), `engine.current_card`, `formulas.seat_price`, `formulas.monopoly_excess`, `heat.controlled_share`, `settlement.d_max`, `arith`. Nothing that reads `rng_state` or `deck`.

### 3.3 Presets (`genome.PRESETS`)

- **Exact** (D4): `CONSERVATIVE`, `SENTINEL_E`, `SENTINEL_F`, `AGGRESSIVE_V4`, `POLITICAL_V2`. The implementer derives the gene values from Appendix A and `bots.py`. For example, `SENTINEL_F` is targets (1,2), all slot_q 1, last_buy 12, heat max 99, rebuy 0, reserve 3000, borrow 1, ltv_use 10000, repay 13, all Standard, no offices, lobby off, PR 101, lowest-heat events, P0. `AGGRESSIVE_V4` is `SENTINEL_F` with PR 55 and aggressive events.
- **Hypothesis probes**: hand-written genomes injected into Stage A so that the likeliest exploits are certainly evaluated:
  - H1 C2+C3 hold + Regulator (cooling 6) + PR on projected heat >= 60.
  - H2 C2+C3 hold + Gouge on all controlled firms from Q11.
  - H3 "Q12 conglomerate snap": C2 early, C3 control bought in Q11-Q12 (slot2_q 11).
  - H4 political_v2 with retainers off and Reinforce below 60 (Reinforce at 2000 per quarter-equivalent is cheaper than every v2.1 retainer).
  - H5 Audit C2 before takeover (seat price x 0.85) + C2+C3.
  - H6 political_v2 + Subsidy from Q11 at heat <= 65 (12000 cash vs 3000 score for 15 Heat).
  - H7 borrow max at ltv_use 8000 + seat 3 of C1/C2 + repay from Q12.
  - H8 AG first, then surf Heat 60-70 with Quash at 70 (DOJ starts at 71 with AG).
  - H9 political_v2 with priced events (heat_price 200, inf_price 250).

## 4. Search method and compute budget

**Evaluation**: `evaluate(genome, seeds, jobs) -> list of run records`. Each record is the montecarlo record `(seed, score, status, divest, margin, heat, q)` plus behaviour counters: actions by type, offices captured, controlled firms at the end, max Heat, final debt, PR/Quash/Subsidy uses. Work runs on a fork pool over (genome, seed) tasks in fixed order, so results are identical for any `--jobs`.

There is a cache, `cache.jsonl`, keyed by `sha256(genome indices) + cfg-dump hash + seed`. The cache never changes results; a test checks this.

**Stages** (seed-game counts at the default scale f = 1):

| stage | what | seeds | evals | seed-games |
|---|---|---|---:|---:|
| A screen | 5 exact presets + 9 probes + 306 random genomes (uniform per gene) | 1-40 | 320 | 12,800 |
| B confirm | union of the top 8 per objective (at most 40 unique) | 1-200 | <= 40 | 8,000 |
| C refine | per objective (5): (1+8) hill climb, 7 generations, from the best Stage B genome for that objective | 1-100 | 5 x 56 | 28,000 |
| C' polish | max-median only: every gene +/-1 index from the C winner (<= 82 neighbours), take the best, one sweep | 1-100 | <= 82 | 8,200 |
| B2 finals | top 3 per objective (B and C pooled) re-ranked | 1-200 | <= 15 | <= 3,000 |
| D validate | those <= 15 finalists | 1001-1500 | <= 15 | 7,500 |
| E ablation | each of the 5 objective winners: neutralize each lever group it actually uses (counter > 0), at most 8 groups | 1-200 | <= 40 | <= 8,000 |
| **total** | | | | **<= 75,500** |

- **Mutation**: pick k in {1,2,3} genes (search RNG). For each, with probability 3/4 move the index by +/-1 (clamped); otherwise draw a uniform index. The child is accepted only if its fitness tuple is strictly greater than the parent's (section 5). If a whole generation brings no gain, the climb stops early (it counts toward the stop rule, section 10).
- **Ablation groups** and their neutral settings:
  - takeovers beyond the first (truncate `targets`)
  - seat 3 off
  - borrowing off
  - repay never
  - all Standard
  - offices off (plan (), lobby off, mask 0, reinforce off, powers off)
  - retainers off
  - reinforce off
  - audit off
  - quash off
  - subsidy off
  - PR off
  - event rule lowest-heat
- **Cost**: 12-15 s per 200 seeds x 1 bot is about 0.06-0.075 s per seed-game. At 0.072 s the total is about 91 min, plus BR0 at about 9,100 seed-games, about 11 min. **Total about 102 min**, inside the 110-min wall cap.
- **Scaling**: BR2 measures `c` (seconds per seed-game) on `SENTINEL_F` and on 3 random genomes. With `f = min(1, 0.072 / c)`:
  - `N_A = max(120, floor(320 f))`
  - generations `= max(4, floor(7 f))`
  - polish cap `= floor(82 f)`
  - ablation groups `= max(4, floor(8 f))`

  The stage A, B and D seed sets never shrink. Record `c` and `f` in the report.

## 5. Objectives (all integer, lexicographic fitness tuples, larger is better)

Each is computed from `report.bot_stats` on the evaluated seed set (n runs). Loss = indicted + bankrupt.

| key | objective | fitness tuple |
|---|---|---|
| `max_median` | max median | (median, P10, mean) |
| `max_p90` | max P90 | (P90, median) |
| `max_mean` | max mean | (mean, median) |
| `max_p10_safe` | max P10 with survival >= 98% | (feasible = `surv_n*10000 >= 9800*n`, P10, median) |
| `max_lowloss` | max median with loss <= 1% (Q2) | (feasible = `loss_n*10000 <= 100*n`, median, P10) |

Feasibility on the 100-seed refine set means at most 2 losses for `max_p10_safe` and at most 1 for `max_lowloss`. It is re-checked on validate (at most 10 and at most 5 of 500).

## 6. Balance-failure classification (validate seeds 1001-1500)

Notation: P\_x, A\_x and C\_x are the role bots' stats from BR0 on 1001-1500. The approximate values below are from r09, for orientation only. All comparisons are integer and inclusive. "Low loss" means loss <= 1% (at most 5 of 500).

**RED: balance failure.** Escalate to the PO. Balance cannot be called final.

| id | finding | condition (any validated finalist) |
|---|---|---|
| RED-1 | Dominant median | survival >= 98% **and** `100*median >= 110*P_med` (about >= 142.1k; mirrors the M5 cap) |
| RED-2 | Pareto-dominates Political | low loss **and** `100*median >= 105*P_med` (about 135.7k) **and** `100*P90 >= 105*P_p90` (about 144.3k) **and** `P10 >= P_p10` (about 116.4k) |
| RED-3 | Riskless jackpot | low loss **and** (`P10 >= P_med` (about 129.2k) **or** `100*P90 >= 115*P_p90` (about 158.1k) **or** `100*mean >= 115*P_mean` (about 146.8k)) |
| RED-4 | Aggressive role pointless | low loss **and** divest < 20% **and** `P10 >= C_p10` (about 90.8k) **and** `max >= A_max` (about 167k) **and** `median >= A_med` (about 98.1k). Aggressive's ceiling (its only M4 first-on metric) is then reachable without its downside |

**AMBER: report to the PO.** Not a failure by itself.

| id | finding | condition |
|---|---|---|
| AMB-1 | Political not the best typical line | some finalist with survival >= 98% has `100*median >= 103*P_med` |
| AMB-2 | Passive dominance | the `max_median` winner captures no office in at least 50% of runs, or its median number of AP actions per run is <= 4 |
| AMB-3 | Single-lever dependence | ablating one lever group drops a winner's train-set (1-200) median by >= 10% (names the lever) |
| AMB-4 | Aggressive role bot is weak, risk kept | a finalist with loss <= A's loss rate and divest >= 20% beats A on median, P90 **and** max by >= 5% each |
| AMB-5 | Low confidence | train-vs-validate median gap > 5% for a finalist |

**GREEN**: no RED and no AMBER. This means "no exploit found within the family F". It is not a proof.

**INCONCLUSIVE** (overrides GREEN): the search failed its own sanity check. That happens if the train-set `max_median` winner is below `max(P_med, sentinel_f_med)` on the same seeds, or if any exact preset fails reproduction.

**Calibration of the thresholds (a unit test).** Fed r09's `sentinel_f` row with r09 references, the classifier must return AMBER (AMB-1), not RED. sentinel_f fails RED-2/3/4 on P10 (75979) and RED-1 on its median (131129 < 142145). That matches the known worrying-but-accepted state.

**Informational (no verdict)**: re-run `report.build_verdicts` on validate stats with the `max_median` winner in the Political slot. The `max_p90` winner goes in the Aggressive slot if its loss is > 1%, else `aggressive_v4`. M6 rows show "not run". This shows whether M1(iii) (C median 50-80% of P) and M4 survive optimal play.

## 7. Report format and file locations

Code (new; nothing existing is edited):
- `tools/mve_ref/bestresponse/__init__.py`: empty.
- `genome.py`: `GENES`, `decode`, `validate`, `sample(rng)`, `mutate(g, rng)`, `genome_id`, `PRESETS`, `PROBES`, `ABLATIONS`.
- `policy.py`: `make_bot(genome) -> bots.Bot`.
- `evaluate.py`: `evaluate`, `stats`, `fitness[key]`, cache, and a CLI (`--preset NAME | --genome FILE#KEY`, `--seeds`, `--jobs`). The CLI prints JSON stats and elapsed seconds.
- `classify.py`: thresholds, `classify(finalists, refs) -> rows`, `render_md`, `render_json`.
- `search.py`: the CLI driver for stages A-E. Flags: `--out`, `--budget` (seed-games, default 80000), `--max-wall-min` (default 110), `--scale` (f, default from the timing probe), `--search-seed`, `--smoke`, `--refs DIR` (default `tools/mve_ref/reports/br00-ref-validate`).
- Modules insert their parent directory into `sys.path`, as `montecarlo.py` does.
- Tests: `tools/mve_ref/tests/test_bestresponse.py`.

Outputs:
- `tools/mve_ref/reports/br00-ref-train/` (montecarlo, seeds 1-200)
- `tools/mve_ref/reports/br00-ref-validate/` (montecarlo, seeds 1001-1500)
- `tools/mve_ref/reports/br01-search/`, containing:
  - `report.md`, `report.json`: deterministic, no timestamps or absolute paths. Wall time and `c` go in a separate `timing.json`, so the reports stay byte-stable.
  - `winners.json`: genomes per objective plus finalists, as indices and decoded values.
  - `trace.jsonl`: one line per evaluation (stage, genome_id, seeds, fitness).
  - `cache.jsonl`
  - `timing.json`

`report.md` sections:
1. Provenance: cfg dump, seed sets, search seed, budget used versus cap, f, stop reason, and the `state_hash` of the first seed per finalist.
2. Reference table: role bots plus sentinels e/f on train and validate.
3. One table per objective: winner genome in plain words (for example "C2 Q1, C3 Q2; borrow shortfall; Regulator; PR at projected 60; Gouge C2 from Q11"), train and validate stats in spec 9.5 columns, ratios versus P, A and C, and the paired win rate versus `political_v2` and versus `aggressive_v4`.
4. Classification table: id, condition, measured, threshold, result.
5. Ablation table: lever, median delta, P90 delta, loss delta.
6. Behaviour summary per winner: controlled firms at Q12, offices held, PR/Quash/Subsidy/Reinforce uses, divest and margin rates, max Heat, final debt.
7. Search trace summary: best fitness per stage and generation.
8. Preset reproduction check.
9. Role-swap verdicts (informational).
10. Overall verdict line: `BR01: RED | AMBER | GREEN | INCONCLUSIVE (ids...)`.

## 8. Milestones

Run every command from the repo root `/Users/thaariq/Documents/gamefy app`. `PY` = `/usr/local/bin/python3` (the interpreter TUNING_LOG uses). The test suite runs as `cd tools/mve_ref && MVE_PROP_GAMES=300 $PY -m pytest -q`; this plan calls that "the full suite". Implementers: `implementer` (Sonnet). BR3 and BR4's `classify.py` may proceed in parallel worktrees once BR2 has merged.

### BR0: Reference baselines and timing (no code)
- **In scope:** running `montecarlo.py`; new report dirs `br00-ref-train` and `br00-ref-validate`; recording timing in PLAN.md.
- **Out of scope:** every source file, `config.py`, every existing report.
- **Acceptance:**
  1. `$PY tools/mve_ref/montecarlo.py --seeds 1-200 --out tools/mve_ref/reports/br00-ref-train` exits 0. `report.json` has `stats` for conservative, political_v2, aggressive_v4, sentinel_e and sentinel_f.
  2. `time $PY tools/mve_ref/montecarlo.py --seeds 1001-1500 --out tools/mve_ref/reports/br00-ref-validate` exits 0. The political_v2 median is within +/-2% of 129086 (r08 held-out median); expect a small difference, because this is a 500-seed subset.
  3. Running each command twice gives byte-identical `report.json` (`cmp` exits 0).
  4. PLAN.md records wall seconds and seconds per seed-game (wall / (13 x 500)).

### BR1: Genome and policy
- **In scope:** `bestresponse/__init__.py`, `genome.py`, `policy.py`, and `tests/test_bestresponse.py` (genome, policy and lint tests).
- **Out of scope:** `engine.py`, `state.py`, `bots.py`, `report.py`, `montecarlo.py`, `config.py`, every other module, golden files, existing tests (read and import only).
- **Acceptance:** `cd tools/mve_ref && $PY -m pytest tests/test_bestresponse.py -q -k "genome or preset or lint or observation or candidates"` passes all tests, which are:
  - `test_gene_snapshot`: gene names, order and grid lengths equal a literal in the test (41 genes).
  - `test_bounds`: 2,000 `sample` + `mutate` draws (fixed seed) always pass `validate`. `validate` raises on index -1 and on index len(grid). `decode` is total.
  - `test_presets_exact`: for each of the 5 exact presets and seeds 1-20, `state_hash(run_game(seed, make_bot(P))[0]) == state_hash(run_game(seed, NAME)[0])`.
  - `test_observation_lint`: the source of `policy.py` and `genome.py` contains no match for `rng_state|\.deck\b|deck_pos|\.seed\b`.
  - `test_float_lint`: `tests/test_lint.lint_source(src, False)` returns [] for every `bestresponse/*.py`.
  - `test_candidates_sane`: for 50 sampled genomes, 9 probes and seeds 1-3, every candidate the policy emits is reduced on the current state. None is rejected for `malformedAction`, `wrongPhase`, `badFirm`, `badOffice`, `badStance` or `badTarget`. Affordability rejections are allowed, because the harness falls through. Every finished game has no `rejected` event in its log, ends in `runOver`, and finance phases use <= 16 actions.
- The full suite passes, with the previous pass count plus the new tests.
- **Fallback:** if `POLITICAL_V2` cannot be made exact after one debugging attempt, document the divergence in the test and require the median on seeds 1-200 to be within 1%. Two failures go to `debugger` (CLAUDE.md).

### BR2: Evaluator, objectives, cache, timing probe
- **In scope:** `evaluate.py` and its tests.
- **Out of scope:** as BR1, plus `genome.py` and `policy.py` (bug fixes only, with a note).
- **Acceptance:**
  1. `$PY tools/mve_ref/bestresponse/evaluate.py --preset SENTINEL_F --seeds 1-200 --jobs 0` prints `median`, `p10`, `p90`, `mean`, `max` and `surv_bp`, exactly equal to `sentinel_f` in `br00-ref-train/report.json`, plus `sec_per_game`.
  2. `pytest -k evaluate` covers:
     - (a) jobs=1 and jobs=4 give identical records on seeds 1-12 for 3 genomes.
     - (b) Results with a warm cache equal results with no cache.
     - (c) Every fitness tuple is integer-only and orders hand-built stats correctly, including the infeasible-below-feasible case and boundary counts (2 of 100 losses is feasible for `max_p10_safe`; 3 is not).
     - (d) The selection helpers raise when given any seed > 200.
     - (e) No `rejected` event appears in any evaluated log (the evaluator asserts it).
  3. The timing probe (SENTINEL_F plus 3 random genomes on seeds 1-40) writes `c` and `f`; record them in PLAN.md.

### BR3: Search driver (stages A, B, C, C', B2)
- **In scope:** `search.py` and its tests.
- **Out of scope:** as BR2.
- **Acceptance:**
  1. `$PY tools/mve_ref/bestresponse/search.py --smoke --out "$TMPDIR/brsmoke1"` finishes in < 3 min. Smoke settings: N_A = 12, screen seeds 1-8, refine seeds 1-8, train seeds 1-16, 1 generation, polish cap 4, validate seeds 1001-1016, ablation 2 groups. Running it again into `brsmoke2` gives `cmp brsmoke1/report.json brsmoke2/report.json` exit 0, and the same for `winners.json`.
  2. `pytest -k search` covers:
     - (a) the sample/mutate sequence from the search seed is reproducible
     - (b) the hill climb accepts only strict improvements and never returns a worse genome than its start
     - (c) budget accounting: the seed-games used never exceed `--budget`, including when the cap hits mid-stage, in which case the stage truncates in fixed order
     - (d) `--max-wall-min 0` stops at the first stage boundary and still writes a report with `stop_reason: wall`
     - (e) presets and probes are always in Stage A
     - (f) Stage A to C never evaluate seeds > 200

### BR4: Validation, ablation, classification, full run
- **In scope:** `classify.py`, stages D and E in `search.py`, tests, and the output dir `reports/br01-search/`.
- **Out of scope:** as BR2. No knob, default or bot changes.
- **Acceptance:**
  1. `pytest -k classify` covers:
     - (a) The r09 `sentinel_f` row against r09 references gives AMBER (AMB-1), not RED.
     - (b) For each RED/AMBER rule, a hand-built stat exactly at the threshold triggers it, and one unit below does not.
     - (c) The INCONCLUSIVE path fires when the winner is below the references.
     - (d) Rendering is deterministic.
  2. Full run: `$PY tools/mve_ref/bestresponse/search.py --out tools/mve_ref/reports/br01-search` exits 0. It respects `timing.json` wall <= 110 min and seed-games <= the budget. `report.md` contains all 10 sections and ends with the verdict line.
  3. Replay check: `$PY tools/mve_ref/bestresponse/evaluate.py --genome tools/mve_ref/reports/br01-search/winners.json#max_median --seeds 1001-1500` reproduces the validate stats in `report.json` exactly.
  4. The full suite passes.
  5. `/proj-review`: `runner`, then `reviewer` (Opus). The reviewer gets this plan, the diff, the test summary and `br01-search/report.md`.

### BR5: Findings hand-off (docs only)
- **In scope:** append a TUNING_LOG entry "br01 best-response diagnostic (not a tuning round)" with the verdict, winners in words, and RED/AMBER ids. Update PLAN.md. Write a short PO summary in chat.
- **Out of scope:** the spec (the PO amends 9.5 and 10), `config.py`, bots, and every knob change.
- **Acceptance:** `grep -n "br01" tools/mve_ref/TUNING_LOG.md` shows the entry. The entry's numbers equal `report.json`.

## 9. What to do with findings

1. **GREEN / INCONCLUSIVE.**
   - GREEN: amend nothing. The PO may update spec 9.5 caveat 2 to say "best-response searched (family F, br01)".
   - INCONCLUSIVE: fix the harness (debugger) and do not draw balance conclusions.
2. **AMBER.** Goes to the PO with the lever named. There is no automatic tuning.
3. **RED.** A new `planner` pass writes a remediation plan. Candidate levers by exploit type are listed below.
   - **In scope** means a whitelisted knob (`montecarlo.KNOB_RANGES`) within PO decision 7's limits: synergy <= 400, seat multipliers within +/-5% of v2.0, monopoly_slope >= 35, cooling_base 3-4, seat2_heat >= 10, and LTV < 7000 (spec 6.6 cascade proof).
   - **PO** means a non-list field or a rule change.
   - Any fix must then **re-pass M1-M6** and **re-run best response** warm-started from the br01 winners (stage C only, about 30k seed-games), because best responses move when knobs move.

| exploit shape | in-scope knobs (whitelist) | needs PO (non-list or rule) |
|---|---|---|
| Passive 2-3 firm hold beats Political (RED-1/2) | `conglomerate_bp`, `synergy_bp`, `seat2_mult_bp`, `seat2_heat`, `monopoly_slope` | value multiple, reversion target (OQ3) |
| Riskless leverage (RED-3 driven by borrowing or seat 3) | `ltv_bp`, `interest_bp`, `interest_hot_bp`, `seat3_mult_bp` | seat-3 Influence cost, forced-sale rate |
| Heat surfing (PR, Quash, AG, Regulator) | `doj_slope_bp`, `cooling_base`, `heat_score_weight` | PR cost/curve, Quash amounts, AG shift, Regulator cooling |
| Reinforce cheaper than retainers | `retainer` | `reinforce_cost`/`gain` |
| Late Gouge / stance timing | `heat_score_weight` | `mod_gouge_bp`, `heat_gouge` |
| Subsidy cash | `heat_score_weight` | `subsidy_cash`/`heat` |
| Audit discount on takeover | (none) | `audited_price_bp`, `audit_heat` |
| Event-choice exploit | (none) | card values (spec 6.9) |
| Q12 conglomerate snap | `conglomerate_bp` | smoothing weights |

## 10. Stop rule

- Stop the search at the first of:
  - the seed-game budget is used up (default 80,000)
  - the wall clock passes 110 min (checked at stage boundaries; a stage in progress finishes its current generation)
  - all stages complete
- Inside stage C, an objective stops early after **2 consecutive generations** without a strict improvement of >= 0.5% on its primary statistic.
- A confirmed RED does **not** stop the run. The PO needs magnitudes for every objective. It only ends the escalation decision: RED means balance cannot be called final.
- No second search run without a new planner decision. In particular, do not widen the family or budget to "look harder" after a GREEN. Exception: a single re-run after an INCONCLUSIVE harness fix.
- Total machine time target: BR0 (about 11 min) + BR2 timing (< 2 min) + BR3 smoke (< 3 min x 2) + BR4 full run (<= 95 min), about 115 min. The full run alone is <= 110 min, hard-capped.

## 11. Risks

| # | risk | mitigation |
|---|---|---|
| K1 | **The family is too narrow, giving a false GREEN.** This is the dominant risk. | Exact presets for all 5 known lines; 9 hypothesis probes; the INCONCLUSIVE rule; report wording "within family F". |
| K2 | The hidden-information leak is accidentally used (`rng_state`, `deck`) | Grep test (BR1); open question Q1 on save-scumming |
| K3 | Winner's curse on train seeds | Validation on 1001-1500 never used in selection; the guard test; AMB-5 gap flag |
| K4 | Compute overrun, because trial reduces deep-copy state and long candidate lists cost more | Seed-game budget, `f` scaling, wall cap, cache. The policy pre-checks affordability, so the first candidate is usually legal. |
| K5 | Noise on low-loss constraints with 100 refine seeds (1 loss = 1%) | Re-check feasibility on 500 validate seeds with the same rate; report counts, not only rates |
| K6 | `POLITICAL_V2` exactness fails on order subtleties (dynamic AG plan, lobby hold) | BR1 fallback: within 1% median, documented |
| K7 | Classifier thresholds are judgement calls | Calibrated so that the known `sentinel_f` fact lands on AMBER; thresholds reuse M5's 1.10 factor; Q3 leaves adoption to the PO |
| K8 | macOS fork-pool issues | Same `multiprocessing.get_context("fork")` pattern as `montecarlo.py`; `--jobs 1` path tested for equality |
| K9 | Findings depend on the config | `cfg` dump and its hash in provenance; the cache keyed on the cfg hash |

## Progress log

(implementer, 2026-12-03; PO decision 13: policies must not read rng_state or deck)

- BR0: DONE. `montecarlo.py --seeds 1-200 --out reports/br00-ref-train` and `--seeds 1001-1500 --out reports/br00-ref-validate` (13 bots, 8 CPUs, default jobs) exit 0; a second run of each is byte-identical (cmp exit 0). Wall: train 14.3 s, validate 39.0 s (second run 42.9 s); CPU (user+sys): train 97.3 s, validate 275 s. Seconds per seed-game: 0.0060 wall on 8 workers (39.0 / (13 x 500)); 0.042 CPU-serial (275 / 6500), the figure that matters for the serial `c` in section 4 (plan assumed 0.072). political_v2 validate median 129296 vs r08 129086 (+0.16%, inside +/-2%). Validate refs: conservative med 94767 p10 90725 p90 96859 max 98321; political_v2 med 129296 p10 116192 p90 137330 mean 127583; aggressive_v4 med 97654 p10 79676 p90 118038 max 171120 surv 95.8% divest 87.8%; sentinel_e med 120868; sentinel_f med 131716 p10 77189 p90 151907 surv 99.4%.
- BR1: DONE. New: bestresponse/{__init__,genome,policy}.py, tests/test_bestresponse.py. All 5 presets (CONSERVATIVE, SENTINEL_E, SENTINEL_F, AGGRESSIVE_V4, POLITICAL_V2) reproduce their scripted bot bit-exactly (state_hash equal on seeds 1-20 each; POLITICAL_V2 needed no fallback). `pytest tests/test_bestresponse.py -k "genome or preset or lint or observation or candidates"`: 13 passed. Full suite: 333 passed (319 before + 14 new). Clarifications: buy_heat_max value 99 means "no heat limit" (a literal heat+15 > 99 check would skip purchases at Heat >= 85 that the scripted bots make); `test_gene_snapshot` is named `test_genome_gene_snapshot` so the plan's -k filter selects it.
- BR2: DONE. New: bestresponse/evaluate.py (+ evaluate tests in tests/test_bestresponse.py); output dir reports/br02-timing/timing.json. Check 1: `evaluate.py --preset SENTINEL_F --seeds 1-200 --jobs 0` prints median 129759, p10 75759, p90 150010, mean 120986, max 157570, surv_bp 10000; the full stats dict equals `sentinel_f` in br00-ref-train/report.json exactly; 981 ms wall on 8 CPUs, sec_per_game 0.004907. Check 2: `pytest -k evaluate`: 8 passed (jobs 1 vs 4 identical, warm cache == cold == none, fitness ints and boundary counts 2/3 of 100, seed guards > 200 raise, rejected-event assertion, behaviour counters, probe shape). Check 3 (probe, serial, SENTINEL_F + 3 random genomes, seeds 1-40, 160 games): c = 0.023520 s per seed-game (SENTINEL_F 0.023089; random 0.024409 / 0.022848 / 0.023732), so f = min(1, 0.072/c) = 1 (f_permille 1000); the plan's 0.072 s assumption is 3x pessimistic on this machine, and with 8 workers wall cost is about 0.005 s per game. Full suite after BR2: 341 passed.
- BR3: DONE (stages A, B, C, C', B2; stages D/E and classify.py are BR4 and not implemented). New: bestresponse/search.py, search tests. Check 1: `search.py --smoke --out $TMPDIR/brsmoke1` finished in 3.5 s wall (8 CPUs; 608 seed-games, stop_reason complete); a second run into brsmoke2 gives `cmp` exit 0 for report.json, winners.json and trace.jsonl. Check 2: `pytest -k search`: 9 passed (rng reproducibility, strict hill climb, budget never exceeded with prefix truncation, wall 0 stops after stage A with stop_reason wall and a written report, presets+probes always in A, no seed > 200 in A-C, smoke reproducibility). Full suite: 349 passed (319 original + 30 new). Interpretation notes: N_A is the total stage-A size, so smoke N_A = 12 gives the fixed 14 (5 presets + 9 probes) and no random genomes; budget counts unique (genome, seed set) evaluations (cache hits do not matter); the wall check runs after every stage and before every generation, so `--max-wall-min 0` runs stage A and then stops. Early observation (smoke, 16 train seeds; confirmed on seeds 1-200 outside the search): probe H9 (political_v2 + priced event choice, heat_price 200, inf_price 250) has median 146285, P10 137761, P90 153747, survival 100% on seeds 1-200, against political_v2 128692 / 115900 / 137666; this is above the RED-1/RED-3 magnitudes of section 6 and points at the event-choice lever. Unvalidated (BR4 does validation).
- BR4 (minus the long run): DONE; the full search was NOT run (implementer, 2026-12-03). New: bestresponse/classify.py (RED/AMBER/GREEN/INCONCLUSIVE per section 6, all thresholds in `classify.THRESH`, integer cross-multiplied comparisons, INC-1 winner below max(P, sentinel_f) on train, INC-2 preset reproduction, INC-3 nothing validated, INC-4 br00 reference mismatch). Changed: bestresponse/search.py (stage D validate finalists on 1001-1500 via the worker pool, stage E one-lever ablation of each objective winner on the train seeds for levers with counter > 0 (13 ABLATIONS), reference bots recomputed from the exact presets on train and validate seeds and checked against br00-ref-validate when the seed range matches, full 10-section report.md/report.json, `BR01: <verdict> (<ids>)` line, role-swap verdicts via report.build_verdicts, winners.json/trace.jsonl/cache.jsonl/timing.json). tests/test_bestresponse.py: 349 -> 371 passed (22 new: 15 classify incl. every boundary, 7 BR4). Smoke run end to end twice (CLI): report.json, report.md, winners.json, trace.jsonl, cache.jsonl byte-identical (cmp); replay via evaluate.py --genome winners.json#max_median reproduces the validate stats. Parallelism: stage D and every other evaluation go through E.evaluate_many with jobs=0 (all CPUs, fork pool; a test asserts jobs=cpu_count reaches the pool). Estimated full run: about 77,500 seed-games (A 12.8k, B <= 8k, C <= 28.5k, C' 8.2k, B2 ~1.2k, D 7.5k, E <= 8k, references 3.5k not charged) at 0.0049-0.0072 s per game wall on 8 CPUs (0.0235 s serial) = about 6.5-10 min, far below the 110-min cap. Calibration discrepancy for the planner: section 6 says r09 sentinel_f must classify AMBER (AMB-1), but sentinel_f is only 101.5% of Political's median (131129 vs 129223) so AMB-1 at 103% does not fire and the classifier returns GREEN (not RED); AMB-1 would need a threshold <= 101. Kept 103 as written; `test_classify_r09_sentinel_f_calibration` asserts the real behaviour and the amb1_pct=101 variant.
- BR5: out of scope for this pass
