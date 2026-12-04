# Plutocracy MVE Engine: Python Reference + Monte Carlo Build Plan

Status: DRAFT v1 (planner, Opus). Source of truth for rules: `docs/plutocracy-mve-spec-v2.md` (cited as "spec §n"). This plan does not change the spec. **No simulation results exist yet; every M1-M6 target is unverified.** (This file is separate from `PLAN.md`, which covers a different product.)

## 0. Goal
Build a deterministic, integer-only Python 3 reference engine for spec v2 (§4-§6) in `tools/mve_ref/`, prove it against U1-U19 and P1-P7 (§9.1-9.2), drive it with the scripted bots (§9.3), and build a Monte Carlo harness that judges M1-M6 (§9.4) and supports a logged, one-knob-at-a-time tuning loop. Out of scope: Swift `MVEEngine`, P8 parity on the Swift side, UI, monetisation, naming (§3).

## 1. Decisions made (with reasons)
| # | Decision | Reason |
|---|---|---|
| D1 | A small module package in `tools/mve_ref/`, not the single `mve_ref.py` named in §4 | Lets milestones own disjoint files so they can run in parallel. §9 already assumes a `tools/mve_ref/` folder with `tests/` |
| D2 | Python 3 stdlib only for engine/bots/harness. pytest is the only test dependency | Matches the brief. Check first: `python3 -m pytest --version` must print a version |
| D3 | `GameState` is a dataclass holding `rng_state`. `reduce(state, action) -> (state, events)` deep-copies its input | Simple and pure. Speed is acceptable for 7 bots x 1000 seeds |
| D4 | Rules code computes `Rev, Pi, PiBar, V, Vc, Fund` only in settlement and stores them in state. D_max and prices are derived from stored values | §6.6 says D_max changes only when V or seats change. U13/U14 need V/Vc set directly in a fixture |
| D5 | Every rule constant and tuning knob (§9.4 list) lives in `config.py` as a frozen `Config`. `new_game(seed, cfg=DEFAULT)`. Unit tests pin `DEFAULT` = spec v2 values | Tuning can override knobs without touching rule code or breaking U-tests |
| D6 | Float lint for Python (stands in for U19): a tokenize-based test over rules modules rejects `/`, `float`, `round`, `math`, `Decimal`, and number literals containing `.` or `e`. `//` is allowed only inside `arith.py` | §4/§5 forbid floats. U19's grep targets Swift paths that do not exist yet |
| D7 | Arithmetic guard: `tdiv`/`bp` assert every operand and product fits in signed 64 bits | Keeps Swift `Int64` parity possible (§5) |
| D8 | Test names carry spec IDs (`test_U8_...`, `test_P6_...`), so `-k U8` selects them | Gives each milestone a runnable acceptance command |
| D9 | Monte Carlo statistics are integers too: `mean = tdiv(sum, n)`, nearest-rank percentiles on the sorted list (P10 = `s[ceil(10n/100)-1]`, median = lower median `s[(n-1)//2]`), rates in bp | Reports are deterministic and can be diffed byte for byte between runs |
| D10 | Paired seeds = seeds 1..1000, with the same seed for every bot. The deck and the per-quarter DOJ `r` sequence are then identical across bots (§5: draw order is fixed) | Implements "paired" in §9.4 at no extra cost |
| D11 | Tuning changes are recorded in `tools/mve_ref/TUNING_LOG.md`, not in the spec. The owner folds accepted changes into the spec | §9.4 says "record the change in this file" (the spec), but the brief forbids editing the spec |

## 2. Spec ambiguities to resolve before coding
Each item needs a decision. The **Rec** is used as the default unless the product owner (PO) overrides it before M2 starts.

| # | Gap / contradiction (spec ref) | Options | Rec |
|---|---|---|---|
| A1 | Timer semantics (§6.10 6.6) vs DivestLock 4 (§6.8, U10) and recapture "2 quarters" (§6.7). A timer set inside the Heat phase is decremented in the same step 6 | (a) skip decrementing timers set during this Heat phase; (b) set N+1; (c) store "until-quarter" fields | (a). DivestLock 4 then blocks the next 4 quarters, and recapture cooldown 2 blocks the next 2. Audit (2) and Defense (3) are set in Actions and decrement normally, which matches the §6.2 text. U10 asserts DivestLock == 4 right after the divestiture |
| A2 | §7 "injects deck[0] = card 8". There is no injection API | (a) shuffle normally (11 draws), then overwrite the deck with the injected one; (b) skip the shuffle | (a). The draw count stays 11 + quarters (P6) |
| A3 | RNG draws on early loss (P6: "11 + quarters completed") | | Bankruptcy in settlement ends the run with no Heat phase and no draw. Indictment (step 3) ends it before the draw. Invariant: draws = 11 + number of DOJ rolls performed |
| A4 | Margin-loop bound "<= 25" (P6) | count includes or excludes the final break check | Count sweeps + sales only (max 13 + 12 = 25) |
| A5 | P6 per-quarter action count "1+16+2+2" | | 16 caps the non-end Finance actions (the 17th is rejected). `endFinance` and `endActions`/`advance` are the extra 2. In Python, `endActions` and `advance` both run phases 4-6 |
| A6 | Divestiture when the player holds no seats (§6.8) | (a) no effect; (b) Heat -10 anyway | (a). The draw is still consumed and Heat is unchanged |
| A7 | C3 Defense "while C3 is independent" when the purchase is seat 2 (§6.2) | | Test independence before the purchase resolves. Buying seat 2 sets the timer, but it does not matter while C3 is controlled |
| A8 | Audit target (§6.7) | any firm vs independent only | The target must not be player-controlled (else rejected). Minority-held firms are allowed. +8 Heat on every legal use |
| A9 | C4 counter-lobby when the player controls C4 (§6.2, "while independent") | | Only while C4 is not player-controlled |
| A10 | PR more than once per quarter (§6.7) | (a) max 1 per quarter; (b) allow, with u counting this quarter too | (a). U12 and the "every other quarter" series assume one use per quarter |
| A11 | Retainer toggle for an office not held (§6.7) | | Allowed as a pre-arm and paid only while held. A newly captured office decays -10 in its first Heat phase unless its retainer was paid |
| A12 | Event effects on "controlled firms" / "highest-share independent" (§6.9, cards 2, 7, 9, 11) | resolve at event time or at settlement | Resolve against the state at event resolution and store per firm (boost/eventMod plus timer). Card 9 timer 2, others 1. No independent firm means no effect |
| A13 | Card 4 B "LTV 3500 for this qtr's margin check" | settlement only vs every D_max this quarter | Every D_max this quarter (borrow cap, settlement loop, post-divestiture loop). One quarter-scoped `ltv_bp` field |
| A14 | Affordability. §6.9 defines it only for event A | | Every cash or Influence cost must be <= the current amount, else `.rejected`. Actions never push cash below 0. Only cashflow, interest and capital calls can |
| A15 | **Bots do not specify event choices, seat targets, lobby sizes or reserves** (§9.3), but M1-M5 depend on them | per-bot tables vs one shared policy | **PO decision (recorded after review of A15): event choice is per bot, not shared.** Each option is scored by resolving it on a copy and comparing deltas. Conservative and all sentinels: lowest dHeat, then higher dCash, then A. Political: highest (dInfluence + dLoyalty), then lowest dHeat, then higher dCash, then A. Aggressive: highest dCash, then larger Boost on controlled firms, then lowest dHeat, then A. If A is unaffordable, pick B. **PO decision: Political toggles a retainer ON only if cash after paying stays >= 3000** (so it may drop a retainer and lose an office when cash is short; this is intended). **PO decision: Conservative buys one minority seat** (any firm where it holds 0 seats, cheapest first). Bot details are in M4 |
| A16 | M4 ties ("first on a metric", "top score on a seed") | | A tie for first counts as first for every tied bot. Note the tension: M1 (lowest mean) plus M2 (Political P10 >= Conservative P10) leave survival as Conservative's only realistic "first" metric |
| A17 | M1 baseline 52000 is net worth without the Heat penalty. The Q0 score would be 52000 - 5000 = 47000 (§6.11) | | Keep 52000 as written and report it. Flag it to the PO |
| A18 | M6 "calibration mode" switches (§9.4) | | `cfg.calibration=True` disables event effects (the deck is still shuffled, so draws do not change) and AI reactions (C3 always Standard, no counter-lobby). A scripted player keeps C1 Predatory and does nothing else |
| A19 | state_hash and "key fields" are undefined (§4) | | `sha256` of canonical JSON (sorted keys, no spaces, ints/str/lists only) of the full state. Key fields: q, phase, cash, debt, influence, heat, shares, seats, V, offices, rng_state |

Contradiction check: U8, U13, U14, U5-U7, U9 and U18's `t = 1616` were hand-checked against §6 and §7 and are consistent. Hand check of U13: sales 8400 / 11200 / 11200 with sweeps leave cash 800 and debt 0. Not verified: §5's SplitMix64 seed-0 vector (spec risk 5). Spec section numbering: §9.4 tells the team to edit the spec, which conflicts with D11.

## 3. Layout and conventions
```
tools/mve_ref/
  conftest.py          # empty; puts tools/mve_ref on sys.path (pytest rootdir-conftest insertion)
  arith.py rng.py config.py formulas.py            # M1
  state.py settlement.py                           # M2
  engine.py heat.py offices.py                     # M3a
  events.py                                        # M3b
  randplay.py bots.py cli.py golden.py             # M4
  montecarlo.py report.py TUNING_LOG.md reports/   # M5/M6
  tests/test_<area>.py
```
- Do not name any module after a stdlib module (`types`, `random`, `state` is fine). Rules modules = everything except `cli.py`, `montecarlo.py`, `report.py`, `golden.py`, `tests/`. The D6 lint covers rules modules.
- Run every command from the project root. `PROJ="/Users/thaariq/Documents/gamefy app"`. Full suite: `cd "$PROJ" && python3 -m pytest tools/mve_ref/tests -q` must end with `passed` and no `failed`/`error`.

## 4. Milestones
Order: M1 -> M2 -> {M3a || M3b} -> M4 -> M5 -> M6. Only M3a and M3b may run in parallel (implementers in `isolation: worktree`, disjoint files). The rest are sequential. Each build milestone is one `implementer` (Sonnet) session. `runner` (Haiku) runs the acceptance commands and reports a summary. The main session reads the diff and the test output before marking a milestone done. After two failed attempts on the same failure, hand it to `debugger` (Opus). If that fails, stop and ask the PO.

### M1 Primitives (arith, RNG, pure formulas, lint) — FIRST BRIEF
- **In scope:** `conftest.py`, `arith.py` (`tdiv`, `bp`, `isqrt`, `clamp`, int64 guard), `rng.py` (`SplitMix64.next/bounded`, `shuffle12`), `config.py` (`Config` with all spec v2 constants and knobs), `formulas.py` (pure: `monopoly_excess`, `lobby_di(x, heat)`, `doj_p(heat, ag)`, `seat_price(pb, seat_no, heat, audited)`, `fund(rev, mbase)`, `pr_amount(u)`, `quash_amount(k)`), `tests/test_arith_rng.py`, `tests/test_formulas.py`, `tests/test_lint.py`.
- **Out of scope:** state, settlement, engine, everything else.
- **Acceptance:**
  - `python3 -m pytest tools/mve_ref/tests -q -k "U1 or U2 or U3 or U5 or U6 or U7 or U9 or U12 or U18 or lint"` gives all passed. Values must match §9.1 exactly: U1 -130; U2 10/0/0/30; U3 9/15/21 then 15; U5 13200/16800/20400/12000/11220 (pure price only); U6 26400/33600/24000; U7 25616; U9 0/200/3000/7800 and 1000/3000; U12 `pr_amount` for u = 0..5 gives 15,12,9,6,3,3; U18 `bounded` threshold 1616, first 1000 outputs for seeds 0, 1, 2^63 stored as a fixture.
  - U18 seed-0 first output == `0xE220A8397B1DCDAF`. If it differs, **do not change the algorithm to match**. Check the algorithm against §5 line by line, then escalate (risk R2).
  - `test_lint`: an injected `x = 1.5` in a temp copy of a rules file is detected (self-test), and the real tree is clean.
- **DoD:** the commands above pass. No float tokens. The `Config` defaults table matches spec §5-§6 values (reviewed by eye).

### M2 State and settlement (reproduce §7 exactly)
- **In scope:** `state.py` (dataclasses `Firm`, `Office`, `GameState`; `new_game(seed, cfg, deck=None)` per A2; `canonical_json`, `state_hash`), `settlement.py` (`modifiers`, `update_shares`, `valuations`, `cashflow`, `interest`, `pay_retainers`, `d_max`, `margin_call_loop` returning events and iteration count, `settle(state)` in §6.10 step-5 order), `tests/test_state.py`, `tests/test_settlement.py`.
- **Out of scope:** actions, phase machine, Heat/DOJ, events (settle takes boosts/eventMods from state fields).
- **Acceptance** (`python3 -m pytest tools/mve_ref/tests -q -k "U4 or U8 or U13 or U14 or settle"` gives all passed):
  - U4: start table, shares sum 10000, Pi, V, C1 equity 32000, D_max 16000.
  - U8-settlement: a fixture builds the post-Phase-3 state from §7 (C1 Predatory, debt 5000, cash 4800, C2 seat 1, Inf 19). `settle()` gives shares [2393,1901,2854,2852], Pi [2928,2132,4657,5236], V [40272,29748,62328,69372], cash 6729, D_max 18382. Intermediate Raw [2523,1869,2803,2803] is also asserted.
  - U13: sale sequence (C2 8400, C1 seat 2 11200, C1 seat 1 11200), then no seats, debt 0, cash 800, not bankrupt. U14 (debt 40000): debt 9200, cash 0, bankrupt. Iterations <= 25.
  - Spillover cap: three Predatory spillers on one firm give -1200, not -1600. Residual tie goes to the lowest index. Margin clamp at -3000 and 6500.
  - `state_hash` is stable across two `new_game(1)` calls and changes when cash changes.
- **DoD:** all of the above pass, with M1 tests still green. If U8 cannot be reproduced after two attempts, send it to `debugger`. If the spec arithmetic itself is wrong, stop and report to the PO. Do not "fix" the expected values.

### M3a Engine core (phase machine, actions, offices, Heat/DOJ) — parallel with M3b
- **In scope:** `engine.py` (`Action` tagged tuples/dataclasses for every §4 case, `reduce`, phase machine §4/§6.10, the 16-action finance cap, AP, `.rejected(reason)`, `replay(seed, actions)`), `offices.py` (capture, reinforce, retainers, powers, caps, Loyalty, counter-lobby, recapture cooldown), `heat.py` (Heat update, indictment, DOJ roll with an injectable `r`, divestiture, timers per A1, tenure, scoring §6.11), `tests/test_engine.py`, `tests/test_offices.py`, `tests/test_heat.py`. The event phase calls `events.resolve(state, card, choice)` and `events.options(state, card)`. Until M3b merges, use a stub that returns no effect.
- **Out of scope:** `events.py` (owned by M3b; touch only the import), bots, Monte Carlo.
- **Acceptance** (`python3 -m pytest tools/mve_ref/tests -q -k "U5 or U8 or U10 or U11 or U15 or U16 or U17 or engine"` gives all passed):
  - U8-full: via `reduce` with deck[0]=card 8 and §7 actions in order, the end of Q1 gives the U8 values plus Inf 19, Heat 5, debt 5000, q == 2, rng draws == 12.
  - U10 (r 3999 hit gives Heat -10, DivestLock 4; r 4000 no-op), U11, U15, U16, U17. Illegal actions (seat 3 before 2, 3rd Subsidy, buy under DivestLock, wrong phase, 17th finance action) return an unchanged state hash plus `rejected`.
  - Seat-2 purchase gives +12 Heat, or +18 after an earlier divestiture. Seat 3 spends 15 Inf. Interest is 600 bp when Heat >= 50.
- **DoD:** pass. The event stub is clearly marked and replaced at merge.

### M3b Event deck (12 cards) — parallel with M3a
- **In scope:** `events.py` (`CARDS`, `options(state, card) -> list`, `resolve(state, card, choice) -> events`; applies §6.9 per A12-A14; growth override, boosts, eventMods with timers, LTV override per A13), `tests/test_events.py`.
- **Out of scope:** `engine.py`, `state.py` (if a field is missing, request it from the main session; do not edit the file).
- **Acceptance:** `python3 -m pytest tools/mve_ref/tests/test_events.py -q` gives all passed, with at least one test per card and option (24 cases): forced cards 7/11/12, unaffordable A offering only B, the Influence floor at 0 on card 8 B, card 4 fee bp(debt,500) and 0 with no debt, card 11 with no independent firm.
- **Merge** (main session, after both pass): wire the real `events`, then run the full suite.

### M4 Property tests, bots, CLI, golden files
- **In scope:** `randplay.py` (`legal_actions(state)` with discrete amount menus, and a random player driven by a separate SplitMix64 that never touches the game RNG), `tests/test_properties.py` (P1-P7, game count from env `MVE_PROP_GAMES`, default 10000), `bots.py` (7 bots below), `cli.py`, `golden.py`, `tests/test_bots.py`.
- **Bot details (recommended defaults for A15; PO may amend):** All bots use the shared event policy. All bots keep a cash reserve of 3000 before discretionary spends. AP actions are taken in the order listed.
  - Conservative: never borrows. C1 Standard. PR if Heat >= 40 and affordable. Buys seat 1 of the cheapest firm where it holds 0 seats (tie lowest index) if cash >= price + 10000. Never buys seat 2.
  - Political: retainers on for held offices. Capture the next office (Regulator, then AG, then Senate) if Influence is enough. If not, lobby X = min(10000, cash - 3000) if >= 1000. Control C2 (seat 1, then seat 2), borrowing the shortfall if it is within D_max. Audit (target C2 if not controlled, else the highest-share independent firm) if Heat <= 40. Quash if Heat >= 55. Subsidy if Heat <= 35. Reinforce if Loyalty < 60. Standard stances.
  - Aggressive: borrow to D_max every Finance phase. Buy the next seat toward control of C2, then C3, then C4 when affordable. Predatory while S_ctrl < 6000, else Standard. PR if Heat >= 60. Never repays.
  - Sentinels: (a) C1 Gouge, otherwise passive. (b) C1 Predatory, otherwise passive. (c) borrow to D_max each quarter and hold. (d) Political lobby/capture targeting AG then Senate, then Subsidy and Quash at every legal chance.
- **Acceptance:**
  - `MVE_PROP_GAMES=10000 python3 -m pytest tools/mve_ref/tests/test_properties.py -q` gives all passed (P1-P7; P6 includes draws == 11 + DOJ rolls (A3), loop iterations <= 25, and every run ends within 12 quarters). For quick iteration, `MVE_PROP_GAMES=300` is allowed, but the DoD needs 10000.
  - `python3 -m pytest tools/mve_ref/tests -q` (full suite) gives all passed. Bot tests: each bot finishes seeds 1..20 without a `rejected` event (bots only emit legal actions), and is deterministic (same hash twice).
  - `python3 tools/mve_ref/cli.py --seed 7 --bot political` prints a 12-quarter log and a final score line. Exit code 0.
  - `python3 tools/mve_ref/golden.py --out tools/mve_ref/golden` writes 600 JSONL files (seeds 1..200 x 3 main bots). Running it twice gives identical bytes (`diff -r` empty).
- **DoD:** pass. Gate A (section 6) follows.

### M5 Monte Carlo harness, calibration and baseline report
- **In scope:** `montecarlo.py` (CLI `--seeds 1-1000 --bots all --knob name=value ... --out DIR`), `report.py` (stats per D9, the M1-M6 verdict logic per section 5), a calibration runner for M6 per A18, `tests/test_montecarlo.py` (tiny synthetic score lists check percentile/mean/tie logic; the M4 tie rule A16), `reports/` (output only), `TUNING_LOG.md` (header plus a round-0 entry).
- **Out of scope:** changing any rule or default knob.
- **Acceptance:**
  - `python3 -m pytest tools/mve_ref/tests -q` gives all passed.
  - `python3 tools/mve_ref/montecarlo.py --seeds 1-1000 --bots all --out tools/mve_ref/reports/r00-baseline` writes `report.md` and `report.json`. A rerun gives byte-identical files.
  - `--knob lambda_bp=2500` (the default value) reproduces the baseline byte for byte. An unknown knob name exits non-zero.
- **DoD:** the baseline report exists. Its M1-M6 verdicts are recorded as round 0 in `TUNING_LOG.md` **exactly as produced, pass or fail**. Gate B follows.

### M6 Tuning loop (iterative; implementer runs rounds, main session decides)
- **In scope:** `TUNING_LOG.md` and `reports/rNN-*`. Changing knob defaults in `config.py` only after PO acceptance. When defaults change, update the pinned U-tests in the same commit, with a note.
- **Acceptance per round:** the full suite is green (with defaults unchanged, or with knob values the PO accepted). The round's report exists. The log entry is complete (section 5).
- **DoD:** M1-M6 all pass on the defaults, and the PO has accepted the knob set; or a stop condition fires (section 7).

### Later: Swift port (stub, out of scope)
`Packages/MVEEngine`, `swift test` U1-U19 (including the real U19 grep), and P8 replay of the M4 golden files. It needs its own plan.

## 5. Monte Carlo judging, report format, tuning protocol
**Report** (`report.md`, with the same data in `report.json`). One row per bot (Conservative, Political, Aggressive, Sentinel a-d), all integers, money in k, rates in bp shown as %:

| bot | n | mean | median | P10 | P90 | max | survival | indicted | bankrupt | >=1 divest | >=1 margin sale | top-score share (paired, main 3) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|

Survival = neither indicted nor bankrupt. Lost runs score 0 (§6.11) and are included in the score stats. The report also has an M6 table: Q4/Q8/Q12 share for an always-Predatory C1, the §8.2 values (32.7/38.7/41.0%) and the deltas. After that comes a verdict table: each of M1..M6 with every sub-criterion, the measured value, the threshold, and PASS/FAIL. Header: git-free provenance (config dump, seed range, the `state_hash` of seed 1 for each bot).

**Judging (mechanical, in `report.py`):**
- M1: Conservative survival >= 98%, median >= 52000, mean lowest of the 3.
- M2: Political median highest, survival >= 90%, P10 >= Conservative P10.
- M3: Aggressive has the highest P90 and the highest max, indicted 10-30%, divest 20-50%, margin sale 15-40%, bankrupt <= 10%.
- M4: per A16, plus each main bot top on >= 10% of seeds.
- M5: each sentinel median <= 1.10 x Political median.
- M6: |delta| <= 1.0 pp at Q4, Q8, Q12.

M6 is a correctness check, not a tuning target. If it fails, treat it as a bug or spec error. Do not tune lambda to fit it.

**Tuning protocol:**
1. Change one knob from the §9.4 list per round, via `--knob` (defaults are not touched).
2. Rerun the same seeds 1..1000 with all bots.
3. Append to `TUNING_LOG.md`: round #, knob, old -> new, hypothesis (which failing target and why, citing spec §10 risks), report path, M1-M6 verdict diff versus the previous best round, keep/revert.
4. Keep the change only if it fixes its target without breaking a target that passed before. Otherwise revert.
5. Suggested first knobs follow spec §10: Political slowness first (retainers, then synergy). For Aggressive runaway P90, LTV/interest before the multiple.
6. The PO approves the final knob set. Defaults, pinned tests and golden files are then updated together, and the spec is amended by the PO.

## 6. Review gates (Opus budget: at most two)
- **Gate A, after M4** (engine complete): `/proj-review`, where `runner` runs the full suite with `MVE_PROP_GAMES=10000` plus the golden determinism diff, then `reviewer` (Opus) receives spec §4-§6, §9.1-9.3, this plan's section 2 decisions, the M1-M4 diff, and the test summary. Focus: rule fidelity, truncation order, RNG order, timers, bot legality.
- **Gate B, after M5 baseline** (before any tuning): `/proj-review` on `montecarlo.py`/`report.py`, the baseline report and the judging logic against §9.4. This prevents tuning against a mis-measured target.
- No Opus review per tuning round. Any rule change proposed during M6 goes back to `planner`.

## 7. Risks and stop conditions
| # | Risk | Mitigation |
|---|---|---|
| R1 | Truncation drift (`//` vs tdiv), the most likely parity bug (§10.4) | U1, the D6 lint (`//` only in `arith.py`), D7 int64 guard |
| R2 | The SplitMix64 seed-0 vector in §5 is quoted from memory | U18 in M1. If it differs, escalate before M4 golden files |
| R3 | The bot policies (A15) are invented by the planner, and M1-M5 outcomes depend heavily on them | PO confirms A15 before M4. Bot logic is in one file so it can be changed without touching the engine |
| R4 | M4 targets may be jointly infeasible (A16 tension) | Report ties explicitly. Escalate rather than force it |
| R5 | Property tests at 10000 games may be slow because of deepcopy | `MVE_PROP_GAMES` env var. If one run takes over 10 min, profile copy before reducing N |
| R6 | pytest not installed | Check in M1. Installing a dev-only dependency needs user approval |
| R7 | Spec arithmetic errors (U8, U13) | Never edit expected values. Stop and report to the PO |
| R8 | Mean reversion / balance unverified (§10.1-10.3) | That is the purpose of M5/M6. Results are unknown until then |

**Stop and hand back to the PO when any of these happens:**
1. U8, U13/U14 or U18 cannot be reproduced and `debugger` confirms the spec, not the code, is at fault.
2. M6 (calibration) fails by more than 1.0 pp after a debugger pass.
3. After **6 tuning rounds** (one knob each), M1-M5 still do not all pass. Or the best round passes fewer targets than round 0 plus 2.
4. A fix would need a knob outside the §9.4 list or a structural rule change (for example the reversion target, open question 3, or lost-run scoring, open question 2).
5. Any milestone fails twice after a debugger attempt (CLAUDE.md rule).

## 8. Product-owner decisions after the r00 baseline and diagnosis (recorded; spec not yet amended)
Context: r00 failed M1-M5 (report `tools/mve_ref/reports/r00-baseline`); diagnostics X1 (`reports/x01-heatw0`) and X3 (`reports/x03-bots`) are in `docs/plutocracy-tuning-diagnosis.md` and `TUNING_LOG.md`. Key measured fact: `sentinel_e` (take C2 in Q1, then do nothing) has median 128066 vs Conservative 95043, so the trivial 2-firm hold dominates every current active strategy.
1. **Lost-run scoring (spec 6.11 / open question 2):** a lost run scores `min(0, S)`, where S is the normal score formula on the state at the moment of loss. Replaces "lost run = 0". The spec must be amended by the PO when this settles.
2. **M1 rewrite (spec 9.4):** Conservative survival >= 98%; Conservative has the lowest P90 and lowest max of the three main bots; Conservative median >= 85% of the Political-role median. Replaces "median >= 52000" and "lowest mean" (A17 becomes moot).
3. **Bot policy changes allowed:** the r00 bots (`conservative`, `political`, `aggressive`, `sentinel_a..d`) stay frozen under their names; fixed versions are new names (`political_v2`, `aggressive_v2`). `sentinel_e` joins the M5 sentinel set.
4. **Round counting:** diagnostic runs and 200-seed screens do not count toward the 6-round limit; only a 1000-seed run of a candidate default counts.
5. **Presets:** `--bots all` stays the original seven; `--bots full` is the original seven + `sentinel_e` + `political_v2` + `aggressive_v2`; `--main` selects the three main bots for M1-M4 (default the original trio).
6. **Heat-structure knobs approved for tuning** (after the 200-seed screens in `TUNING_LOG.md`): `monopoly_slope`, `seat2_heat`, `cooling_base` join the whitelist (engine plan stop condition 4 lifted for these three only). Any other structural field still needs `--allow-nonlist` and a new PO decision.
Next: re-baseline (`r01`) under the new scoring and targets, then knob rounds R1..R4 per `docs/plutocracy-tuning-diagnosis.md` section 2c, one knob per round, with the diagnosis section 3 stop conditions.

## 9. Product-owner decision 7 (after the 120-evaluation knob search and Opus opinion, `docs/plutocracy-tuning-opinion.md`)
The PO adopted the Opus plan. Target redefinitions (spec not yet amended):
1. **M1(iii):** Conservative-role median is between 50% and 80% of the Political-role median. (M1(i) survival and (ii) lowest P90/max unchanged.)
2. **M3 indictment row:** replaced by: Aggressive-role loss rate (indicted + bankrupt) <= 20% AND Aggressive-role P10 < Conservative-role P10; the frozen `aggressive` bot's loss rate >= 10%. Other M3 rows unchanged.
3. **M4 top-score share:** each main bot has the top paired score on >= 5% of seeds (was 10%).
4. **M5:** unchanged (1.10x, including `sentinel_e`).
5. **Search constraints (screens, not counted):** synergy_bp <= 400; seat1/2/3 multipliers within +-5% of spec; monopoly_slope >= 35; cooling_base 3-4; seat2_heat >= 10; rank by smallest pass margin; top 5 of seeds 1-200 go to seeds 1-1000.
6. **Rounds:** R1 = accepted bundle on seeds 1-1000 (PO accepts the multi-knob bundle as round 1); R2 = same config on held-out seeds 1001-2000, must keep verdicts; R3-R4 single-knob fixes; R5 add sentinels f (hold C2+C3) and g (hold C2+Regulator), escalate to PO if either exceeds 1.10x Political; R6 reserve.

## 10. Product-owner decision 8 (after `docs/plutocracy-tuning-opinion-2.md`)
The PO approved a new rule knob (engine plan stop condition 4 lifted for this field only): `conglomerate_bp`, default 0, whitelisted range 0-3000. Synergy per controlled firm becomes `synergy_bp*(n-1) + conglomerate_bp*max(0, n-2)` where n = firms held. Default 0 must change nothing: tests pass and a 1000-seed rerun must equal `reports/r02-newtargets` exactly. Then add `sentinel_f` (hold C2+C3) and screen seeds 1-200 at conglomerate_bp = 0, 400, 800, 1200 on the best s2 config (gate in opinion-2 section on next steps). `aggressive_v3` needs separate PO confirmation. Earlier search limits (decision 7) stay.

## 11. Product-owner decision 9
`aggressive_v3` approved (new bot name; `aggressive_v2` and earlier stay frozen): like `aggressive_v2` but takes the third controlled firm late (buys during Q9-Q11) while Heat is under a limit. Screen at conglomerate_bp = 0, 200, 400 only (r03 showed passive C2+C3 hold `sentinel_f` beats Political at >= 800 and breaks M5). `aggressive_v3` joins the main-trio role for screens via `--main conservative,political_v2,aggressive_v3`.

## 12. Product-owner decision 10 (after `docs/plutocracy-tuning-opinion-3.md`)
Approved: (1) bot `aggressive_v4` (new name; earlier bots frozen): Standard stance always; buys C2 then C3 (never C4); borrows the full shortfall within D_max, never repays; buys PR when Heat >= 55; no other actions. (2) M4(iii) wording: the Political and Aggressive roles each have the top paired score on >= 5% of seeds; the Conservative role is exempt. (3) Screen K = conglomerate_bp in {0, 250, 300, 350, 400} on seeds 1-200 (best constrained config), `--main conservative,political_v2,aggressive_v4`; every gate needs >= 3% margin. Stop condition: v4 at K=0 not well above v2's 39k median, or no K passes, or R1/R2 loses a verdict -> PO decides (accept dominated Aggressive with explicit wording, or re-open design).

## 13. Product-owner decision 11 (target rewrite after the v4 screens)
Approved rewrites (spec not yet amended), Aggressive role = `aggressive_v4`:
- M3 P90 row: Aggressive P90 > Conservative P90 (replaces "highest of 3").
- M3 max row: Aggressive max >= Political max (kept as "highest of 3", ties count).
- M3 divestiture row: >= 20% (no upper bound; was 20-50%).
- M3 margin-call-sale row: >= 5% (was 15-40%).
- M3 loss-rate (<= 20% and P10 < Conservative P10), frozen-aggressive loss >= 10%, bankrupt <= 10%: unchanged.
- M4: "first on" metric set adds max (6 metrics: mean, median, P10, P90, max, survival); keep "no bot first on all 6" and "each main bot first on >= 1" but the Conservative role is exempt from the second (Political and Aggressive roles each first on >= 1); top-score >= 5% rows for Political and Aggressive roles unchanged.
Tuning round 1 = candidate bundle at K (conglomerate_bp) = 350 on the best constrained config (synergy_bp=100 seat1_mult_bp=11013 seat2_mult_bp=13400 seat3_mult_bp=9950 retainer=2310,3850,4620 heat_score_weight=200 doj_slope_bp=300 monopoly_slope=77 seat2_heat=15 cooling_base=4 ltv_bp=5982 conglomerate_bp=350), seeds 1-1000, `--bots full --main conservative,political_v2,aggressive_v4`. Round 2 = same config on seeds 1001-2000 (must keep verdicts). Defaults are NOT changed until after both rounds and PO approval.

## 14. Tuning round 3 (PO-approved)
Single-knob change vs round 1: conglomerate_bp 350 -> 400 (all other knobs as round 1). Seeds 1-1000 (`reports/r07-round3`), plus confirmation on held-out seeds 1001-2000 (`reports/r08-round3-heldout`). Keep if no verdict that passed in r05 now fails and M4 improves; else revert to 350.

## 15. Product-owner decision 12: adopt round-3 config as the defaults
Defaults become: synergy_bp=100, seat1_mult_bp=11013, seat2_mult_bp=13400, seat3_mult_bp=9950, retainer=(2310,3850,4620), heat_score_weight=200, doj_slope_bp=300, monopoly_slope=77, seat2_heat=15, cooling_base=4, ltv_bp=5982, conglomerate_bp=400 (all other fields unchanged). The default Aggressive role is `aggressive_v4` (`--main` default conservative,political_v2,aggressive_v4) and the default `--bots` preset is `full`; `--bots all` stays the original seven. Golden files and pinned tests are regenerated/re-pinned together. Spec doc amendment is a separate step. Verification: with the new defaults and no --knob, 1000 seeds (1-1000) must reproduce r07-round3 verdicts and stats exactly.

## 16. Spec amended
`docs/plutocracy-mve-spec-v2.md` is amended in place to **v2.1** (filename kept; "Revision v2.1" changelog block near the top). It now reflects PO decisions 1-12 and the adopted defaults; no code, config or report changed in this step, and no simulation was run.
- Folded in: tuned values (6.4-6.8, 6.11), the `conglomerate_bp` rule (6.4), lost-run score min(0, S) (6.11; open question 2 closed), section 9.4 targets in their final judged wording with the role bots `conservative` / `political_v2` / `aggressive_v4` and sentinels a-f, the updated knob list (9.4), a new section 9.5 Balance status (r09 and held-out r08 numbers plus caveats), updated risks (10) and open questions (11, including a decision-needed item on the Aggressive fantasy), and Appendix A (bot policies).
- Worked examples: section 7 and the 9.1 expected values stay as v2.0 values, pinned on `config.SPEC_V2` (golden set archived in `golden_spec_v2/`); hand-recomputed v2.1 values are added beside them and are not test-pinned. Section 8.1 and 8.3 have v2.1 columns/tables; 8.2 is unchanged (lambda not tuned; r09 calibration within 0.12 pp).
- D11 is now discharged for the round-3 knob set: `TUNING_LOG.md` remains the record for any future tuning, and the spec must be amended again if defaults change.
- Remaining PO items (spec section 11): title, paid-unlock price/scope, session length, monetization (now unblocked), and whether the Aggressive profile (high ceiling, about 85% divestiture, median about Conservative's) is the intended fantasy.

## 17. Product-owner decision 13 (best-response check)
Policies must NOT read the RNG state or the shuffled deck (best-response plan open question 1: blocked). The other open questions in `docs/plutocracy-best-response-plan.md` follow the plan's own recommendations unless the implementer reports a problem. Suspend/resume DOJ-roll save-scumming is recorded as a product question for the app (not tuning).

## 18. Product-owner decision 14 (BR01 fix, `docs/plutocracy-br01-fix-plan.md`)
Approved: PO-1 (a): `reinforce_gain` 25 -> 10, field whitelisted for tuning (range to be set in KNOB_RANGES, e.g. 0-50), as the candidate config (defaults not yet changed); PO-2: promote a natural `political_v3` as the Political role reference (political_v2 stays frozen as an informational "novice Political" row); PO-4: classifier refs move to the new trio, with an informational "BR best / political_v2" skill-gap row (Q1: informational, no limit). Q3 confirmed: cash-for-Heat (Subsidy, cards 1/6/10) is intended Political cover; political_v3 uses it. PO-3 (`aggressive_v5`) only if FX4 needs it (separate approval). PO-5 (adopt defaults) after BR02 is non-RED. Stop rule: two best-response re-runs (BR02, BR03); if BR03 is still RED the PO decides.

## 19. Product-owner decision 15 (aggressive_v5)
FX4 (r10/r11, `political_v3`, `reinforce_gain`=10): M1, M2, M5, M6 pass; M3 max row marginal and M4 fails (Aggressive first on no metric; top-score share 0.10%). Approved: PO-3, `aggressive_v5` (FX3b in `docs/plutocracy-br01-fix-plan.md`): C2 and C3 from Q1, borrow the full shortfall, Standard stances until Q11, all controlled firms Gouge from Q11, political event choice, PR at Heat 55. Q2 accepted for the MVE: the late Gouge squeeze is the visible, Heat-costing Aggressive endgame (no valuation rule change). One repeat of FX4 only; if it still fails the planner is consulted (stop rule).

## 20. Opus opinion on M3 P10 clause (r12/r13, `reinforce_gain`=10, political_v3 + aggressive_v5; PO decision pending)
- Failing clause: Aggressive P10 < Conservative P10. A=91364 vs C=90794 (r12), 90907 vs 90549 (r13). The same sign on both seed sets means the gap is real, not noise.
- P10 is a weak proxy for "Aggressive carries real downside". A has 28 losses (r12) and 23 (r13) scoring <= 0, while C has none. That puts A's bottom 2-3% far below C, but those runs sit under the 10th percentile.
- Rejected options:
  - Lower-tail spread (P50-P10). A=65401/64624 vs C=4233/4298, so it passes about 15x. It measures width, not level, so an A that strictly dominated C would also pass. This is goalpost moving.
  - A tolerance on P10 (for example within 1%). The threshold would be fitted to the data.
  - Tuning aggressive_v5. The FX4 repeat is used up under the §19 stop rule.
- Recommended replacement row (expected shortfall, the standard formalisation of the original intent): "Aggressive-role loss rate (indicted+bankrupt) <= 20% AND Aggressive-role mean of the bottom decile (lowest ceil(n/10) scores, tdiv) < Conservative-role mean of the bottom decile". A P10 vs C P10 stays as an informational row.
  - Upper bound on A's bottom-decile mean: 72x91364/100 = 65782 (r12) and 77x90907/100 = 70000 (r13).
  - C's value is not in report.json, but it must be at least C's minimum. It will pass unless C's minimum is below about 66k, which is unlikely given C's 100% survival and P10 near 90.8k.
  - Checking it needs a report.py stat and deterministic reruns of r12 and r13. These are not tuning rounds.
- Fallback with no code change: replace the P10 clause with "Aggressive survival < Conservative survival (strict)". It passes (97.2/97.7 vs 100), but it is weak, because a single loss satisfies it.
- Do not let this hinge on M2's thin margin (P over A median +3.7%/+4.3%). That margin compares Political with Aggressive. The P10 clause compares Aggressive with Conservative.
- Any rewrite is post-hoc and must be recorded as a PO decision that cites r12/r13.

## 21. PO decision 16: M3 P10 clause replaced by bottom-decile mean

Approved by the PO after the §20 Opus opinion. The M3 row "Aggressive loss rate <= 20% AND Aggressive P10 < Conservative P10" is replaced by "... AND Aggressive-role bottom-decile mean < Conservative-role bottom-decile mean" (lowest ceil(n/10) scores, tdiv). P10 comparison is kept as an informational row. Post-hoc: motivated by r12/r13 (A P10 91,364 vs C 90,794; 90,907 vs 90,549). Re-judged as r14-bd (seeds 1-1000) and r15-bd-heldout (1001-2000): M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4 on both; bottom-decile means A 55,458 / 59,493 vs C 89,340 / 89,439. Not a tuning round. Suite: 394 passed. Next: BR02 (reinforce_gain=10, roles CONSERVATIVE, POLITICAL_V3, AGGRESSIVE_V5).

## 22. PO decision 17: adopt the BR01-fix candidate as the new defaults (FX6)

Approved by the PO after the FX5 review (PASS-WITH-NOTES, no BLOCK; suite 394 passed) and BR02 (AMBER, not RED). Not a tuning round.
- **Changed:** `config.py` default `reinforce_gain` 25 -> 10, with `SPEC_V2` pinning `reinforce_gain=25` explicitly; `report.DEFAULT_MAIN` and `classify.DEFAULT_ROLES` / `DEFAULT_ROLE_PRESETS` -> `conservative, political_v3, aggressive_v5` (CONSERVATIVE, POLITICAL_V3, AGGRESSIVE_V5); `montecarlo.py` docstring and `--main` help; tests asserting the old defaults (the PO-12 trio stays reachable through `--main` / `--roles`; spec-pinned tests stay on SPEC_V2). `br00-ref-train` and `br00-ref-validate` regenerated under the new defaults (only `political_v2` differed; see TUNING_LOG).
- **Not changed:** engine rules, bots, every other config field, `golden/` (0 of 600 files change: no golden bot plays Reinforce), `golden_spec_v2/`.
- **Verification:** no-flag `montecarlo.py` on 1-1000 (`reports/r16-defaults`) and 1001-2000 (`reports/r17-defaults-heldout`) equal r14-bd / r15-bd-heldout in every stat and verdict except the provenance knob line. M1-M6 all pass on both. Spec amended to v2.2.
- **AMBER items for the PO (findings, not tuning; BR02, `reports/br02`):**
  1. **AMB-3, breadth of the best exploit.** The best line (median 176130, 108.7% of `political_v3`) depends on several levers: ablating `offices` drops the train median by 43631 (24.6%) and `seat3` by 31709 (17.9%); the exploit is not one switch that a single rule change would remove.
  2. **Thin M2 margin.** Political median is above Aggressive's by 3.7% (162540 vs 156765) on 1-1000 and 4.3% on 1001-2000.
  3. **Exploit P90 is within 1.1% of the RED-3 line.** 189926 against 115% of political_v3 P90 = 192065 (98.9%). Its median (108.7%) is 1.3 points under the RED-1 line (110%).
  - To reproduce BR02: `python3 tools/mve_ref/bestresponse/search.py --out tools/mve_ref/reports/br02 --knob reinforce_gain=10 --warm tools/mve_ref/reports/br01/winners.json --roles CONSERVATIVE,POLITICAL_V3,AGGRESSIVE_V5 --scale 1000` (knob no longer needed at the new default; keep it to match the stored provenance). BR03 is not run; the stop rule allows one more best-response re-run only after a single economy change.

## 23. Swift port
Planned in `docs/plutocracy-swift-port-plan.md` (draft v1, 2026-12-03; replaces the section 4 "Later: Swift port" stub): `Packages/MVEEngine`, golden replay (no bot port), milestones S0-S9, PO questions in its section 7. Done: S0-S9 and the hardening pass are complete and committed (0fa1a17); 219 Swift tests, parity on macOS and the iOS 26.5 simulator.

## 24. Save/resume and thin SwiftUI shell
Planned in `docs/plutocracy-save-and-shell-plan.md` (draft v1, 2026-12-04): save format (seed + action log + final hash, commit-before-publish), `GameSession`, legal-actions API, access tightening, `Packages/PlutocracyCore`, app under `apps/plutocracy/`; milestones V0-V9, PO questions in its section 10. Built: V0-V9 and review fixes are done (results in that plan's sections 9 and 11; current status in root `PLAN.md`).
