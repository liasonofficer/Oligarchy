# Untitled Capital-and-Control Sim (title TBD; v1 working title "Plutocracy Mobile"): Game Design and MVE Spec v2

Status: DRAFT v2.2. Revises v1 after adversarial review (v2.0), folds in the tuned values the product owner adopted (v2.1), then the BR01 fix and new role bots (v2.2). Balance numbers are tuned by Monte Carlo simulation of scripted bots and checked once by a bounded best-response search (section 9.5, BR02: AMBER); they are not yet validated against humans.

## Revision v2.2 (BR01 fix adopted; new role bots)
Sources: `docs/plutocracy-engine-plan.md` sections 18-22 (PO decisions 14-17), `docs/plutocracy-br01-fix-plan.md`, `tools/mve_ref/TUNING_LOG.md`, `tools/mve_ref/config.py`, reports `r14-bd` / `r15-bd-heldout` (judged) and `br02` (best response). No rule changed other than those listed.

| # | Change | v2.1 -> v2.2 | Sections |
|---|---|---|---|
| S1 | Reinforce gain (`reinforce_gain`) | +25 -> **+10** Loyalty for 5,000 (BR01 exploit: at +25 Reinforce was a cheaper office upkeep than the retainer; see 6.7). Reinforce cost stays 5,000 | 6.7 |
| S2 | Role bots | Political role `political_v2` -> **`political_v3`**; Aggressive role `aggressive_v4` -> **`aggressive_v5`** (PO decisions 14, 15). `political_v2` and `aggressive_v4` stay as frozen, reported, unjudged bots | 9.3, 9.4, Appendix A |
| S3 | M3 row (iii) | "A P10 < C P10" -> **"A mean of the bottom decile < C mean of the bottom decile"** (PO decision 16, post-hoc, not a tuning round). The P10 comparison stays as an informational row (not part of M3's 7 verdict rows) | 9.4 |
| S4 | `--bots full` and `--main` defaults | 13 -> **15** bots; default trio `conservative,political_v3,aggressive_v5` (PO decision 17) | 9.3, 9.4, App. A |
| S5 | Balance status | r09 / r08 replaced by **r14-bd / r15-bd-heldout** (M1-M6 pass on both seed sets); new best-response result **BR02: AMBER** (best exploit median 108.7% of `political_v3`; AMB-1, AMB-3; not RED) | 9.5, 10 |
| S6 | Worked examples | Section 7 and 9.1 stay as v2.0 values on `SPEC_V2`, which now **pins `reinforce_gain` 25 explicitly**; the only example touching Reinforce (U15, reinforce at 90 -> 100) gives the same result at gain 10 (90 + 10 = 100, cap 100) | 9.1 |

Unchanged in v2.2: every other rule and number, including all v2.1 values (R1-R14), the stance table, event deck, RNG and arithmetic rules. Goldens: `tools/mve_ref/golden/` is byte-identical to its v2.1 version (no frozen-trio bot uses Reinforce), `golden_spec_v2/` unchanged.

## Revision v2.1 (tuned, adopted design)
Sources: `docs/plutocracy-engine-plan.md` sections 8-15 (PO decisions 1-12), `docs/plutocracy-tuning-diagnosis.md`, tuning opinions 1-3, `tools/mve_ref/TUNING_LOG.md`, `tools/mve_ref/config.py` (authoritative for every number) and reports `r09-new-defaults` / `r08-round3-heldout`. No rule changed other than those listed.

| # | Change | v2.0 -> v2.1 | Sections |
|---|---|---|---|
| R1 | Synergy per extra controlled firm | 200 -> **100** bp | 6.4, 8.1 |
| R2 | **New rule:** conglomerate bonus. Synergy per controlled firm = `synergy_bp*(n-1) + conglomerate_bp*max(0, n-2)` | none -> **400** bp (PO decision 8) | 6.4, 8.1 |
| R3 | Seat multipliers 1 / 2 / 3 | 11000 / 14000 / 10000 -> **11013 / 13400 / 9950** (seat 2 at Heat >= 50 stays 17000) | 6.5, 8.1 |
| R4 | Takeover Heat (reaching 2 seats) | +12 -> **+15** (re-control after divestiture stays +18) | 6.5, 8.1, 8.3 |
| R5 | LTV | 5000 -> **5982** bp | 6.6, 6.9 card 4, 7, 8.1 |
| R6 | Retainers Regulator / AG / Senate | 1500 / 2500 / 3000 -> **2310 / 3850 / 4620** | 6.7 |
| R7 | Monopoly excess slope | 50 -> **77** | 6.8, 8.3 |
| R8 | Base cooling | 3 -> **4** (6 with Regulator) | 6.8, 7, 8.3 |
| R9 | DOJ slope | 200 -> **300** bp per point (caps at 100% from Heat 94 without AG) | 6.8 |
| R10 | Heat score weight | 1000 -> **200** per point | 6.11, 8.1 |
| R11 | **Lost-run score** | 0 -> **min(0, S at the moment of loss)** (PO decision 1; closes open question 2) | 6.11, 11 |
| R12 | Monte Carlo targets M1, M3, M4, M5 rewritten as finally judged; role bots `conservative` / `political_v2` / `aggressive_v4`; sentinels a-f; knob list updated | PO decisions 2, 3, 6, 7, 10, 11 | 9.3, 9.4, Appendix A |
| R13 | Worked examples: section 7 and 9.1 kept as **v2.0 values** (pinned on the `SPEC_V2` preset; `golden_spec_v2/` archives the v2.0 golden files) with v2.1 recomputations added; 8.1 and 8.3 recomputed; 8.2 unchanged (measured within 0.12 pp) | - | 7, 8, 9.1 |
| R14 | New section 9.5 Balance status (measured results and caveats); risks and open questions updated (new: Aggressive fantasy decision, monetization unblocked) | - | 9.5, 10, 11 |

Unchanged in v2.1: everything else, including lambda, stance weights and margin mods, the 12x multiple, interest 400/600 bp, office capture costs, Quash/Subsidy/PR, event cards, RNG and arithmetic rules.

## 0. Changes from v1

Source: `Plutocracy_Mobile___Game_Design___MVE_Spec.md` (v1). Section 6 stays the engine core. All numbers here are **design targets until the Monte Carlo harness (section 9.4) has been run**. Nothing in this document is a simulation result.

*v2.1 note: this table is the v2.0 history and keeps v2.0 numbers. Rows 1c, 1d, 4, 5 and the score row are superseded in part by the Revision v2.1 table above (for example C2 control now costs 29295 and LTV is 5982 bp). Measured results are in section 9.5.*

| # | Problem in v1 | Fix in v2 | Section |
|---|---|---|---|
| 1a | Controlled firm passes 100% of profit to the player, but equity is counted as 2/3 V | Cashflow is **pro-rata to seats** (seats/3 of profit). Equity is also seats/3 of V. The same fraction is used everywhere | 6.4 |
| 1b | Minority 25% payout undefined | Independent firms pay out 2500 bp of positive profit as dividends, and a minority seat receives 1/3 of that | 6.4 |
| 1c | Takeover of C2 costs 0.75V and yields about 11%/qtr against 4% interest | Seat multipliers 1.10 / 1.40 / 1.00 (control costs 0.833V), synergy cut from +5% to +2% per extra firm. C2 control now costs $30.0M for about $2.53M/qtr; cash payback is about 11.8 quarters, and recovering the takeover premium takes about 4.5 quarters if debt-financed | 6.5, 8.1 |
| 1d | D_max = 1.5 x equity, so each takeover raises D_max by more than it costs (leverage spiral) | D_max = **50% (5000 bp) of collateral value**. Collateral has **no** $15M floor. A C2 takeover raises D_max by $12M against a $30M cost | 6.6, 8.1 |
| 2 | Share compounds with no mean reversion (Predatory 20% -> about 90% in 12 qtrs) | 25% (2500 bp) per-quarter reversion toward each firm's baseline share. Always-Predatory 20% firm -> about 41% at Q12 (equilibrium about 42%) | 6.3, 8.2 |
| 3 | Margin call under-specified and can cascade | Deterministic loop: cash sweep first, then sell seats in a fixed order at 70%, proceeds repay debt, recompute D_max, repeat. Provably terminates (at most 12 seats). Zero seats with debt above cash means Bankruptcy. Collateral ignores the $15M floor | 6.6 |
| 4 | Heat toothless (Quash -22 unlimited; Regulator -4 vs -7 ambiguous; Subsidy+Quash money printer) | Cooling = 3, or 5 with Regulator (single definition). Quash -15/-10/-5, max 3 per run. Subsidy +$12M/+15 Heat, max 2 per run. PR has a 4-quarter diminishing window. Net Heat per strategy is shown | 6.7, 6.8, 8.3 |
| 5 | DOJ frequency, divestiture effect, re-buy and AG discontinuity undefined | Roll **every quarter**, p = 200 bp x max(0, H - 60 - A), where A = 10 with AG (linear, no jump). Divestiture: -10 Heat, 4-quarter re-buy lock, re-control Heat +18 | 6.8 |
| 6 | C3 flips Predatory on one seat purchase, margin collapses to -5%, seats get cheap | Predatory own margin is now -800 bp (C3 stays at +12%). C3 "Defense" lasts 3 quarters per purchase, then reverts. Seat price uses **max(V, fundamental value at base margin)**, so stance cannot cheapen seats | 6.2, 6.5 |
| 7 | Undefined inputs | Profit at t=-1 = profit at t=0. Seats bought in fixed order 1 -> 2 -> 3. Lobby "Effective Cash" = cash spent. Spillover never hits the spiller's co-controlled firms. Loyalty cap 100. Counter-lobby applies even when a retainer is paid. Office score is per quarter held (tenure), not a Q12 snapshot. All 12 event cards are specified | 6.1-6.9 |
| 8 | Floating point (floor((0.6-0.4)*50) = 9) | Money in integer $1k, rates in bp, truncation toward zero, integer sqrt. Float types are forbidden in the engine | 5 |
| 9 | "1 tap = 1 quarter" vs a 6-phase turn | Honest claim: first run 8-15 min, experienced run 5-8 min. Three phases are auto-resolved. Suspend/resume at any phase | 2 |
| 10 | Monetization sprawl, Legal Bailout by ad, unsourced D1 figure, IP risk | One paid unlock + optional rewarded ads. Bailout removed. D1 figure dropped. Distinct title recommended. Subscription and weekly boards deferred | 3 |
| - | Score: $25M per office at Q12 and $2M per Heat | $2M per office-quarter held (tenure), $1M per final Heat point. Lost runs score 0 | 6.11 |

## 1. Concept (short context)

A portrait, one-handed, turn-based iOS **capital-and-control sim**. The player acts as a shadow owner: they buy board seats, capture political offices, and manage one Antitrust Heat meter over a fixed **12-quarter run**. The MVE has 1 industry (Cloud and AI Infrastructure), 4 companies with 3-seat boards, 3 offices, credit with margin calls, and 2 AP per quarter. The design pillars kept from v1 are:
- 3-seat boards (2 seats = control).
- Additive, visible modifier tags on every number (for example `Base 20%`, `Predatory -8%`).
- Heat as the anti-snowball brake.
- A short, structured run with a score.

Tabs: Portfolio, Market, Power, Shadow (unchanged from v1 section 3).

## 2. Session length and turn flow

The v1 claims "1 tap = 1 quarter" and "3-5 minute sessions" are withdrawn.

| Phase | Interactive? | Default if the player just taps Next |
|---|---|---|
| 1 Event | Yes: one A/B choice (some cards are forced) | none, a choice is required (2 taps) |
| 2 Stance and Finance | Optional | previous stances, retainers and debt persist |
| 3 Actions (2 AP) | Optional | AP unused |
| 4 AI Rivals | **Auto** | shown as a 1-line log |
| 5 Settlement | **Auto** | animated summary, skippable |
| 6 Heat and DOJ | **Auto** | DOJ roll animation only when p > 0 |

**Honest session claim:** a first run takes **8-15 minutes**, and an experienced run takes **5-8 minutes** (estimate, to be validated in playtest). The minimum is 3 taps per quarter (event choice + Next + dismiss summary), so 36 taps per run. The engine state can be saved at every phase boundary. A "session" can be 3-5 minutes and 4-6 quarters, with the run resumed later. Marketing copy should say "a full run in about 10 minutes".

## 3. Monetization and scope recommendations (not a rewrite)

1. **Launch = free core run + one paid unlock** (a single "Full Game" IAP that unlocks remaining eras/scenarios as they ship). Rewarded ads are optional and give cosmetic or informational rewards only (for example, preview the next event card). No ads after purchase.
2. **Remove "Legal Bailout" by ad.** It voids the Indictment loss condition and corrupts any leaderboard. Ad-assisted runs are flagged and excluded from boards.
3. **Drop the "~31-33% D1 retention" claim.** It is unsourced. Set retention targets only after a soft launch.
4. **IP / naming risk:** "Plutocracy" is the title of an existing PC game. "Inspired by" and "Plutocracy Mobile" invite trademark and store-review trouble. Choose a distinct title and run a trademark search before any public build.
5. **Defer** the subscription ("Inner Circle"), weekly seeded leaderboards and multi-pack bundles until there is D7/D30 data from soft launch. The seeded-run architecture (section 4) already supports weekly seeds later at no extra cost.

## 4. Engine architecture contract

- **Package:** a pure Swift package `MVEEngine`. It has no UIKit/SwiftUI dependency, no `Foundation` randomness, no `Date`, and **no `Double`/`Float`** in rules code (enforced by a lint/grep test). The UI only renders `GameState` and sends `Action`s.
- **Types:**
  - `GameState`: a value type (`struct`, `Equatable`, `Codable`) holding all state, including `rng: SplitMix64` and `phase`.
  - `Action`: an enum. Cases: `chooseEvent(A|B)`, `setStance(firm, stance)`, `setRetainer(office, Bool)`, `borrow(k)`, `repay(k)`, `endFinance`, `lobby(k)`, `buySeat(firm)`, `captureOffice(o)`, `reinforce(o)`, `usePower(o, target?)`, `prSpin`, `endActions`, `advance` (runs the auto phases).
  - `Event`: an enum of facts for the log and UI (for example `.sharesUpdated`, `.marginCallSold(firm, seat, proceeds)`, `.dojRoll(p, r, hit)`).
- **Core function:** `reduce(state: GameState, action: Action, rng: SplitMix64) -> (GameState, SplitMix64, [Event])`. It is pure. Illegal actions return the state unchanged plus `.rejected(reason)`. The convenience wrapper keeps `rng` inside `GameState`.
- **Phase state machine:** `event -> finance -> actions -> aiRivals -> settlement -> heatDoj -> (event of next quarter | runOver)`. Each phase accepts only its own actions. `advance` from `actions` runs phases 4-6 atomically. Finance accepts at most 16 actions per quarter, so termination is guaranteed against adversarial input.
- **Save format (v1, replaces the v2.2 snapshot design; PO decision, docs/plutocracy-save-and-shell-plan.md):** text, one flat JSON scalar array per line, `\n` endings. Line 1: `["plutocracy-save", formatVersion, rulesVersion, preset, configDigest, seed, actionCount, finalHash]` (seed as a decimal string; configDigest = SHA-256 of the preset's canonical config dump). Then one accepted action per line in canonical `Action` form. No `GameState`, RNG state or deck is stored.
- **Load:** validated in a fixed order (size, line format, header, magic, format, rules version, preset, config digest, seed, count <= 252). Then the log is replayed from `newGame(seed, preset)` through `reduce`. Any malformed or rejected action, or a final `stateHash` different from `finalHash`, fails the load. There is no "snapshot wins" rule: every loaded value is produced by the engine.
- **Versioning:** any change to rules, Config defaults or action syntax bumps `rulesVersion` or changes `configDigest`. Older saves are then incompatible: archived to history as abandoned, never migrated in the MVE.
- **Commit-before-publish:** every accepted action is durably written (temp file, flush, atomic rename) before its events or resulting state reach the UI. A failed write publishes nothing. There is no fallback to an earlier file. After a kill, resume replays the log; if the last action was `advance`, the quarter summary (including the DOJ result) is rebuilt by replay and shown.
- **Seed secrecy (accepted MVE trade-off):** the seed determines the deck and every DOJ roll. It is stored in plain text in Application Support; engine internals (deck, RNG, seed) are not public API, but this is hygiene, not a hard boundary. Acceptable for an offline single-player game; it must be replaced by server-held seeds before any leaderboard or shared/weekly seed.
- **Implementation note (Swift port, no rule change):** the Swift reducer has two rejection reasons the Python reference does not: `malformedState` (state arrays, deck or current card have the wrong shape; only a hand-built or corrupted state can trigger it) and `amountTooLarge` (a lobby spend whose Influence product would overflow Int64; unreachable inside the section 5 arithmetic bound). Both replace a Python exception or an unbounded integer result and never fire on a legal game. Action lists are strict JSON scalars: a number written with a fraction or exponent (`1000.0`, `1e2`) is a malformed action even when integral, in both implementations. A save loader must validate value ranges itself. Details: `docs/plutocracy-swift-port-plan.md`, hardening section.
- **Python reference:** `mve_ref.py` implements the same rules with Python ints only. **Golden files** are JSONL with one line per action: `{action, state_hash, key fields}`. They are generated by Python for seeds 1..200 x 3 scripted bots. The Swift test suite replays them and asserts byte-equal canonical JSON of the key fields. Both implementations must pass the section 9 unit tests.

## 5. Units, arithmetic and RNG

- **Money:** `Int64` in **$1k units** (k). $100M = `100_000`.
- **Rates and shares:** `Int` in **basis points** (bp), where 10000 = 100%. Share vectors always sum to exactly 10000.
- **Heat, Influence, Loyalty, AP:** small integers.
- **Division:** `tdiv(a, b)` truncates **toward zero** (Swift `/`). Python must not use `//`, which floors toward minus infinity: `-1307500 // 10000 = -131`, but the rule requires `-130`. Use `q = abs(a)//abs(b); q = -q if (a<0)^(b<0) else q`.
- **Helper:** `bp(x, r) = tdiv(x * r, 10000)`. Every product is computed before the division, with exactly one truncation per helper call, in the order written in section 6. Intermediates fit in Int64 (largest is about 2.7e16, in share weights).
- **Square root:** `isqrt(n)` is the integer floor sqrt (Newton or binary search). There is no float sqrt.
- **Float bug fixed:** Monopoly Excess at 60% share = `tdiv((6000-4000)*50, 10000) = 10`. v1's IEEE `floor((0.6-0.4)*50)` gives 9.
- **RNG = SplitMix64** (64-bit state, all arithmetic mod 2^64: Swift `&+ &*`, Python `& 0xFFFFFFFFFFFFFFFF`):
  ```
  next(): state += 0x9E3779B97F4A7C15
          z = state
          z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9
          z = (z ^ (z >> 27)) * 0x94D049BB133111EB
          return z ^ (z >> 31)
  bounded(n): t = (2^64 - n) mod n        # Swift: (0 &- n) % n ; Python: (2**64 - n) % n
              repeat x = next() until x >= t; return x mod n
  ```
  Initial state = seed. Commonly published first output for seed 0 is `0xE220A8397B1DCDAF`. **Not re-verified here: the first parity test must confirm it.**
- **RNG call order (fixed):**
  1. At init, Fisher-Yates shuffle the 12-card deck: for i = 11 down to 1, j = bounded(i+1), swap(i, j). That is 11 draws.
  2. In every Heat phase, exactly one `bounded(10000)` draw for DOJ, **even when p = 0**.
  3. There is no other randomness (AI is deterministic). Total draws in a full run = 11 + 12 = 23.

## 6. MVE engine core

### 6.1 Starting state (Quarter 0)
- Industry revenue pool `R_0 = 100_000` k. Growth is `g = 200` bp per quarter unless an event overrides it.
- Player state:
  - `cash = 20_000`, `debt = 0`, `influence = 10` (cap 100), `heat = 5`, `AP = 2` per quarter.
  - Holds seats 1 and 2 of C1, so C1 is Controlled with stance Standard.
- **History:** `profitPrev_i = profit_0_i` (the profit at t=-1 equals the profit at t=0). Without this, C1's smoothed profit would be 0.6 x 4,000 = 2,400 and V = 28,800 instead of 48,000.

### 6.2 Companies and AI archetypes (start table re-verified)

`Rev_0 = bp(100_000, S)`, `Pi_0 = bp(Rev_0, M_base)`, `V_0 = 12 x Pi_0` (because profitPrev = profit_0).

| ID | Name | Baseline/start share S (bp) | Base margin (bp) | Rev_0 | Pi_0 | V_0 | AI behaviour while independent |
|---|---|---:|---:|---:|---:|---:|---|
| C1 | Apex Cloud | 2000 | 2000 | 20,000 | 4,000 | 48,000 | Player starts with seats 1-2 |
| C2 | Nimbus Core | 2000 | 1500 | 20,000 | 3,000 | 36,000 | Always Standard |
| C3 | Vortex AI | 3000 | 2000 | 30,000 | 6,000 | 72,000 | Predatory if S < 2500 **or** DefenseTimer > 0, else Standard |
| C4 | Titan Systems | 3000 | 2200 | 30,000 | 6,600 | 79,200 | Standard. Counter-lobbies when player controlled share > 5000 |

Checks:
- Shares: 2000+2000+3000+3000 = 10000.
- Profits: 20,000 x 0.20 = 4,000; 20,000 x 0.15 = 3,000; 30,000 x 0.20 = 6,000; 30,000 x 0.22 = 6,600.
- Valuations: 12 x 4,000 = 48,000; 12 x 3,000 = 36,000; 12 x 6,000 = 72,000; 12 x 6,600 = 79,200.
- Player C1 equity = tdiv(48,000 x 2, 3) = 32,000 (matches v1's $32M).

**C3 Defense:** when the player buys any C3 seat while C3 is independent, `DefenseTimer_C3 = 3`. This is set on each purchase, not added. The timer decrements at the end of each quarter, so C3 is Predatory in the AI phases of that quarter and the next 2, then reverts to Standard unless its share is below 2500. This replaces v1's permanent flip. The cheap-seat exploit is closed by the price basis in section 6.5, not by the timer.

### 6.3 Market share (with mean reversion)

Stances:

| Stance | Weight P (bp) | Own margin mod (bp) | Spillover to other owners' firms (bp) | Heat per controlled firm per qtr |
|---|---:|---:|---:|---:|
| Standard | 10000 | 0 | 0 | 0 |
| Predatory | 13500 | **-800** (v1: -2500) | **-400** each, total cap -1200 | +3 |
| Gouge | 8000 | **+1000** (v1: +1500) | 0 | +6 |

Why the margin mods changed:
- At -2500, a Predatory 20%-margin firm runs at -5%, so the stance only makes sense as a suicide weapon, and C3 collapses to the $15M floor (issue 6).
- At -800 it runs at +12%. The cost is real but positive (8.2).
- Gouge at +1500 out-earned Standard even at its long-run share: about 13.0% x 35% = 4.56% of the pool vs 20% x 20% = 4.00%. At +1000 the long-run figure is 13.0% x 30% = 3.90% < 4.00%, so Gouge is a short-term cash grab, not a dominant stance.

Share update, in settlement, with B_i = baseline share from 6.2 and `Boost_i` from events (bp, default 0):
```
W_i    = S_i * P_i * (10000 + Boost_i)                  (Int64, no division)
Raw_i  = tdiv(W_i * 10000, sum_j W_j)
Next_i = Raw_i + tdiv((B_i - Raw_i) * 2500, 10000)       (lambda = 2500 bp)
residual = 10000 - sum_i Next_i ; add residual to the firm with largest Next_i (tie -> lowest index)
```
- Because sum of B = 10000, the reversion term preserves the total up to truncation, and the residual step makes the sum exactly 10000.
- The minimum possible share is about 0.25 x B_i, which is at least 500, so no firm can reach 0.
- **Spillover rule:** a Predatory firm applies -400 bp to every firm **not under the same controller**. The player's Predatory firm never hits the player's other *controlled* firms, but it does hit firms where the player holds only a minority seat. Independent AI firms have distinct owners. Each firm's total spillover is capped at -1200 bp.

### 6.4 Margin, profit, valuation, cashflow
```
M_i     = clamp(Mbase_i + stanceMod_i + spill_i + senate_i + synergy_i + audit_i + eventMod_i, -3000, 6500)
Rev_i   = bp(R_t, S_i)
Pi_i    = bp(Rev_i, M_i)                                  (may be negative)
PiBar_i = tdiv(6000 * Pi_i + 4000 * PiPrev_i, 10000)
V_i     = max(15_000, 12 * PiBar_i)                       (price/score value; floor kept)
Vc_i    = max(0, 12 * PiBar_i)                            (collateral value; NO floor)
Fund_i  = 12 * bp(Rev_i, Mbase_i)                         (fundamental value at base margin)
```
- `senate_i` = +500 bp on each player-controlled firm while the player holds Senate Chair (v1: +800).
- `synergy_i` = `synergy_bp x (n - 1) + conglomerate_bp x max(0, n - 2)` on each controlled firm, where n = number of controlled firms. v2.1: `synergy_bp` = **100**, `conglomerate_bp` = **400**, so a controlled firm gets 0 / +100 / +600 / +1100 bp at n = 1 / 2 / 3 / 4 (v2.0: +200 x (n - 1), no conglomerate term; v1: +500 per firm). The conglomerate term is zero at n <= 2, so the 2-firm economics of change 1c are only touched by the `synergy_bp` cut; it rewards a full 3-firm monopoly, which also carries the Heat brake (6.8). It sits inside the margin clamp.
- `audit_i` = -1000 bp while the firm's AuditTimer > 0.
- After settlement, `PiPrev_i := Pi_i`.

**Ownership and cashflow** (one rule: seats/3 of everything):

| Relationship | Equity counted | Cash to player per quarter |
|---|---|---|
| Controlled (2-3 seats) | `tdiv(V_i * seats, 3)` | `tdiv(Pi_i * seats, 3)`. Signed: losses are a capital call on the player |
| Minority (1 seat, independent firm) | `tdiv(V_i * 1, 3)` | `tdiv(bp(max(Pi_i, 0), 2500), 3)`. Independent firms pay out 25% of positive profit; the player gets 1/3 of that |
| None | 0 | 0 |

### 6.5 Board seats and control
- Each firm has seats 1 (Institutional), 2 (Founder), 3 (Political). **The player always holds a prefix:** they may only buy seat `n+1`, where n is the number of seats they currently hold. Buying seat 3 before seat 2 is illegal (the action is rejected). Losing seats always removes the highest-numbered seat first.
- Price basis: `PB_i = max(V_i, Fund_i)`. A firm whose value fell because of stance, spillover or audit still costs at least its base-margin fundamental. This closes the C3 cheap-seat exploit.
- Seat prices (1 AP each):

| Seat | Cash | Extra |
|---|---|---|
| 1 | `bp(tdiv(PB,3), 11013)` (v2.0: 11000) | - |
| 2 | `bp(tdiv(PB,3), 13400)` (v2.0: 14000), or 17000 if Heat >= 50 (unchanged) | reaching 2 seats = **Controlled**, **+15 Heat** (v2.0: +12; +18 if the firm was ever divested from the player, unchanged) |
| 3 | `bp(tdiv(PB,3), 9950)` (v2.0: 10000) | +15 Influence spent |

- An audited firm (AuditTimer > 0) has every seat cash price multiplied by `bp(price, 8500)`.
- Seats cannot be bought while `DivestLock_i > 0`.
- v2.0 priced seat 3 at exactly V/3 (no discount; v1's 0.85 multiplier converted cash into score for free). v2.1's 9950 is a 0.5% discount on V/3, paid for with 15 Influence; tuning accepted it (multipliers were held within +/-5% of v2.0).
- v2.1 note: the re-control Heat (+18) is now only 3 above a first takeover (+15), versus 6 in v2.0. Not re-tuned.
- On gaining control the stance is set to Standard. On losing control the firm becomes independent and its AI rule applies from the next AI phase.

### 6.6 Credit, interest, margin call, bankruptcy
- `Collateral = sum_i tdiv(Vc_i * seats_i, 3)` and `D_max = bp(Collateral, LTV)`, with **LTV = 5982 bp** in v2.1 (v2.0: 5000; card 4 B still overrides it to 3500 for one quarter). D_max is recomputed whenever V or seats change.
- **Borrow** (Finance phase only): any amount up to `max(0, D_max - debt)`.
- **Repay:** any amount up to `min(cash, debt)`.
- **Interest** (settlement): `bp(debt, 400)`, or `bp(debt, 600)` if Heat >= 50 at the start of settlement. It is paid from cash and never capitalised.
- **Margin call loop** (end of settlement; also re-run after a Divestiture):
  ```
  loop:
    if debt <= D_max and cash >= 0: break
    if debt > 0 and cash > 0:                       # 1. cash sweep
        pay = min(cash, debt); cash -= pay; debt -= pay; continue
    if player holds no seats:
        if cash >= 0 and debt == 0: break           # unreachable but explicit
        -> BANKRUPTCY (run lost)                     # cash < 0, or debt > 0 with cash == 0
    sell one seat:                                   # 2. forced sale
        target = minority holdings first (smallest V_i, tie lowest index),
                 else the highest-numbered seat of the controlled firm with smallest V_i
        proceeds = bp(tdiv(V_i, 3), 7000)
        cash += proceeds; recompute control, Collateral, D_max; emit .marginCallSold
  ```
- **Termination:** each iteration either strictly reduces debt (sweep), removes one seat (at most 12), or ends the run.
- **No cascade amplification:** selling a seat cuts collateral by c = Vc/3, so D_max falls by 0.5982c (v2.0: 0.5c). Proceeds are at least 0.7c because V >= Vc. The next sweep therefore closes the gap by at least 0.1018c per sale (v2.0: 0.2c). The argument needs LTV < forced-sale rate (7000 bp); any future LTV tuning must keep that.
- Bankruptcy requires zero seats and remaining cash < 0, or debt not covered. A player with no seats and enough cash simply has the debt swept and continues.

### 6.7 Political offices

| Office | Capture | Retainer per qtr, v2.1 (v2.0; v1) | Passive | Active power (1 AP, max 1 per qtr) | Run cap |
|---|---|---|---|---|---|
| Industry Regulator | 25 Inf | **2,310** (1,500; 3,000) | Cooling +2 (total 6 in v2.1; 5 in v2.0) | Targeted Audit: +8 Heat. Independent target gets AuditTimer = 2 (-1000 bp margin, seat price x 0.85) | none |
| Attorney General | 40 Inf | **3,850** (2,500; 5,000) | DOJ curve shifted by A = 10 (6.8) | Quash Probe: cost 8,000. Heat -15 / -10 / -5 on the 1st / 2nd / 3rd use | **3 per run** |
| Senate Chair | 55 Inf | **4,620** (3,000; 6,000) | +500 bp margin on controlled firms | Emergency Subsidy: +12,000 cash, +15 Heat | **2 per run** |

Rules:
- **Capture** (1 AP): requires `influence >= cost`, spends it, sets Loyalty = 70. Recapture is blocked for 2 quarters after an office is lost.
- **Loyalty:**
  - Cap **100**.
  - Heat phase: -10 unless the retainer was paid this settlement. A paid retainer means 0 decay, never a gain.
  - **Reinforce** (1 AP): 5,000 for **+10** (v2.0 and v2.1: +25). Why: the BR01 best-response search exposed Reinforce at +25 as a cheaper office upkeep than the retainer. 5,000 for +25 covers 2.5 quarters of decay, so about 2,000 per quarter plus 1 AP, against the Senate retainer of 4,620 per quarter (2.3x cheaper, and the Loyalty cap of 100 lets the player bank decay). That made the retainer a trap option and put the best response far above the Political reference (`docs/plutocracy-br01-fix-plan.md`, section 2). At +10, one Reinforce only offsets one quarter of decay for 5,000 per quarter, which is dearer than every retainer (2,310 / 3,850 / 4,620; hand arithmetic from the plan figures), so the retainer is the upkeep and Reinforce is an emergency top-up.
  - **C4 counter-lobby** (AI phase): -10 Loyalty on the held office with the highest capture cost, whenever the player's controlled share (last settlement) is above 5000. It **stacks with** decay and is **not** blocked by the retainer. A retained office under counter-lobby therefore loses 10 per quarter.
  - An office with Loyalty < 50 at the end of the Heat phase is lost.
- **Retainers** are toggles. In settlement each toggled retainer is paid in office order (Regulator, AG, Senate) if `cash >= retainer`. Otherwise it is skipped, without a debt charge.
- **Why retainers were cut:** v2 C1 cashflow at start is tdiv(4,000 x 2, 3) = 2,666 per quarter. v1's 3,000 + 5,000 + 6,000 = 14,000 per quarter was more than 5x the player's income. v2.0 total was 7,000. **v2.1 raises them by 54% to 10,780** (an output of the constrained multi-knob search that the PO accepted as tuning round 1; no single-cause rationale is recorded); still below v1. Per office: Regulator 2,310 vs 2,000 tenure score per quarter, so every office now costs more cash than its tenure score unless its power or passive pays.
- **Money-printer check:** Subsidy + Quash in one quarter = +12,000 - 8,000 = +4,000 cash and 15 - 15 = 0 Heat on first use. On second use: +4,000 and +5 Heat (Quash -10). After that the caps bind. The lifetime maximum from the combo is +8,000 and +5 Heat for 4 AP. Bounded.
- **Lobby** (1 AP): the player chooses spend X with 1,000 <= X <= cash ("Effective Cash" = **cash spent**, not cash held). `Xe = X`, or `tdiv(X*10000, 15000)` if Heat >= 50. `dI = isqrt(tdiv(225 * Xe, 10000))`, which equals floor(15 x sqrt(Xe / 10,000)) exactly. `influence = min(100, influence + dI)`.
- **PR and Media Spin** (1 AP, 8,000): Heat -max(3, 15 - 3 x u), where u = number of PR uses in the previous 4 quarters. Used every quarter: 15, 12, 9, 6, 3, 3, ... Every other quarter: 15, 12, 9, 9, ... (about 4.5 per quarter).

### 6.8 Antitrust Heat and DOJ
Heat is an integer clamped to >= 0. Action Heat (takeover, Audit, Subsidy, event choices, Quash, PR) applies immediately when the action resolves. **Indictment is checked only in the Heat phase.**

Heat phase:
```
excess  = max(0, tdiv((S_ctrl - 4000) * 77, 10000))     S_ctrl = sum of shares of controlled firms (bp); slope 77 (v2.0: 50)
stanceH = 3 * (#controlled Predatory) + 6 * (#controlled Gouge)
cooling = 4 + (2 if Regulator held at start of Heat phase)        base 4 (v2.0: 3)
heat    = max(0, heat + excess + stanceH - cooling)
```
v1 listed both "Regulator -4 passive" and "-7 cooling". v2 has one definition: base cooling plus Regulator +2. v2.1: base 4, total 6 (v2.0: 3 and 5). This avoids stacking 4 + 7. Monopoly excess in v2.1: S_ctrl 6000 -> 15, 7000 -> 23, 8200 -> 32, 10000 -> 46 (v2.0: 10, 15, 21, 30).

| Heat | Band | Effects |
|---|---|---|
| 0-49 | Under the radar | none |
| 50-74 | Scrutiny | Lobby Xe = X/1.5; seat 2 multiplier 1.70; interest 600 bp |
| 61+ (71+ with AG) | DOJ risk | quarterly roll (below), smooth |
| >= 100 | Indictment | run lost (checked before the DOJ roll) |

**DOJ roll: every quarter, in the Heat phase.**
- `p_bp = min(10000, 300 * max(0, heat - 60 - A))`, where A = 10 if the AG is held, else 0. Slope 300 bp per point in v2.1 (v2.0: 200).
- Then `r = bounded(10000)` (always drawn). Divestiture happens if `r < p_bp`.
- v2.1 values without AG: H = 61 -> 3%, 70 -> 30%, 75 -> 45%, 85 -> 75%, **94-99 -> 100% (cap)**. With AG: 75 -> 15%, 85 -> 45%, 99 -> 87%. (v2.0, slope 200: no AG 70 -> 20%, 75 -> 30%, 85 -> 50%, 99 -> 78%; AG 75 -> 10%, 85 -> 30%, 99 -> 58%.)
- Consequence of the cap: without the AG, a player who ends a Heat phase at 94-99 is divested for certain that quarter (and gets the -10 Heat valve).
- The AG adds a constant -10 Heat shift, so there is no 0 -> 25% jump at a ceiling (v1 jumped from 0% at 74 to 25% at 75).

**Divestiture** (at most 1 per quarter):
- Removes the highest-numbered player seat in the controlled firm with the largest V (tie lowest index), or the largest minority if there is no controlled firm.
- Proceeds `bp(tdiv(V,3), 5000)` go **first to debt**, with the remainder to cash.
- **Heat -10.**
- `DivestLock_i = 4` quarters (no seat purchases in that firm).
- Re-gaining control of that firm later costs +18 Heat instead of +12.
- The margin-call loop then re-runs.

### 6.9 Event deck (12 cards, each drawn exactly once per run)
The deck is shuffled once at init (section 5). Quarter q draws card `deck[q-1]`. The choice resolves in the Event phase. Effects tagged "this qtr" apply to this quarter's settlement. If option A is unaffordable (cash or influence), only B is offered.

| # | Card | Option A | Option B |
|---|---|---|---|
| 1 | Whistleblower Leak | Pay 4,000 hush money | +10 Heat |
| 2 | AI Compute Boom | Pool growth 700 bp this qtr, **and** pay 4,000: controlled firms Boost +1000 bp this qtr | Pool growth 700 bp this qtr |
| 3 | Midterm Election Cycle | Pay 5,000: +12 Influence, +3 Heat | Every held office -10 Loyalty |
| 4 | Credit Crunch | Pay refinancing fee bp(debt, 500) (0 if no debt) | LTV 3500 bp instead of the normal LTV (5982 in v2.1; 5000 in v2.0) for this qtr's margin check |
| 5 | Senate Antitrust Hearing | Spend 10 Influence | +8 Heat |
| 6 | Offshore IP Loophole | +6,000 cash, +8 Heat | Heat -2 |
| 7 | Data Center Power Shortage | Pay 3,000: controlled firms exempt | (all firms get eventMod -300 bp this qtr either way, except exempt ones) |
| 8 | Investigative Profile | Pay 3,000 | +6 Heat, -5 Influence (floor 0) |
| 9 | Unionization Drive | Controlled firms eventMod -200 bp this qtr and next | +7 Heat |
| 10 | Sovereign Wealth Co-Investment | +8,000 cash, +5 Heat | nothing |
| 11 | Rival Outage Crisis | Independent firm with the highest share gets Boost -2000 bp this qtr (forced, both options). A adds: controlled firms Boost +1000 bp this qtr, +4 Heat | only the forced effect |
| 12 | Macro Soft Patch | (forced) pool growth 0 bp this qtr | same |

Cards 7, 11 and 12 have forced parts. Card 12 is a non-choice: the UI shows a single "Acknowledge" button that maps to `chooseEvent(A)`.

### 6.10 Turn state machine and settlement order
1. **Event:** draw and resolve the choice.
2. **Finance** (0 AP): set stances of controlled firms, toggle retainers, borrow/repay. Max 16 actions. `endFinance`.
3. **Actions** (2 AP): lobby, buySeat, captureOffice, reinforce, usePower, prSpin. Each costs 1 AP. Each office power can be used at most once per quarter. `endActions` or `advance` (auto-runs 4-6).
4. **AI Rivals:** independent stances (6.2), C4 counter-lobby.
5. **Settlement**, in this order:
   1. `R_t = bp(R_{t-1}, 10000 + g)`.
   2. Modifiers (stance, spill, senate, synergy, audit, event).
   3. Shares (6.3).
   4. Rev, Pi, PiBar, V, Vc, Fund.
   5. Cashflow.
   6. Interest.
   7. Retainers.
   8. Margin-call loop.
6. **Heat and DOJ**, in this order:
   1. Heat update.
   2. Loyalty decay, then office loss.
   3. Indictment check (Heat >= 100 means loss).
   4. DOJ draw and possible Divestiture plus margin loop.
   5. Office tenure +1 for each office still held.
   6. Decrement all timers (Audit, Defense, DivestLock, event mods, recapture cooldown).
   7. If q = 12, score and `runOver`. Else q += 1, AP = 2.

### 6.11 Scoring and run end
```
S = cash + sum_i tdiv(V_i * seats_i, 3) - debt + 2_000 * officeTenure - 200 * heat      (v2.0: - 1_000 * heat)
```
- `officeTenure` = total office-quarters held over the run (maximum 36). Capturing an office in Q12 is worth only 2,000, not v1's 25,000.
- Heat penalty: v1 charged $2M per point (37 Heat cost $74M, more than the starting net worth of $52M). v2.0 halved it to $1M. **v2.1 sets it to $0.2M (200 k) per point.** Reason (diagnosis RC1): at $1M the end-of-run penalty alone was as large as the whole gap between Political and Conservative play, so every active plan scored below doing nothing. Heat still bites through DOJ, 600 bp interest, the 1.70 seat-2 multiplier and Lobby at Heat >= 50.
- **Lost run** (Indictment or Bankruptcy): **Score = min(0, S)**, where S is the formula above evaluated on the state at the moment of loss (Bankruptcy: in the settlement margin loop; Indictment: Heat phase step 3). The loss is recorded. v2.0 scored every lost run 0, which let a loss outscore a surviving run with a negative score and made Aggressive's P90 a loss artefact (diagnosis RC4). Resolves former open question 2. Leaderboards (deferred) would use the same rule.

## 7. Worked example: Quarter 0 and Quarter 1

Fixture: the test injects deck[0] = card 8 (Investigative Profile) instead of using the seed. All money is in k.

**v2.0 values.** This walkthrough uses the v2.0 constants. The reference engine pins it (U8) on the `SPEC_V2` preset in `tools/mve_ref/config.py`, not on the v2.1 defaults. The v2.1 values that differ are recomputed by hand at the end of this section.

**Q0 state:**
- Shares [2000, 2000, 3000, 3000]; Pi [4000, 3000, 6000, 6600]; PiPrev = Pi; V [48000, 36000, 72000, 79200].
- cash 20000, debt 0, Inf 10, Heat 5. Player seats C1 = 2. Collateral = tdiv(48000 x 2, 3) = 32000, so D_max = 16000. Net worth = 20000 + 32000 = 52000.

**Phase 1:** card 8, option A. cash 20000 - 3000 = 17000.

**Phase 2:** C1 -> Predatory. Borrow 5000 (<= 16000). cash 22000, debt 5000.

**Phase 3:**
- Lobby X = 4000 (Heat 5 < 50, so Xe = 4000). dI = isqrt(tdiv(225 x 4000, 10000)) = isqrt(90) = 9. Inf 19. cash 18000.
- Buy C2 seat 1. Fund_C2 = 12 x bp(20000, 1500) = 36000, so PB = max(36000, 36000) = 36000. Price = bp(tdiv(36000, 3), 11000) = bp(12000, 11000) = 13200. cash 4800. C3 DefenseTimer unaffected (the purchase was in C2).

**Phase 4:** C2 Standard. C3 share 3000 >= 2500 and DefenseTimer 0, so Standard. C4 Standard. Player controlled share 2000 <= 5000, so no counter-lobby.

**Phase 5, settlement:**

1. R_1 = bp(100000, 10200) = 102000.
2. Margins (bp):
   - C1 = 2000 - 800 = **1200** (no spill on itself; synergy 0 with 1 controlled firm).
   - C2 = 1500 - 400 = **1100**.
   - C3 = 2000 - 400 = **1600**.
   - C4 = 2200 - 400 = **1800**.
3. Shares:

| | W = S x P x 10000 | Raw = tdiv(W x 10000, sum W) | Reversion tdiv((B-Raw) x 2500, 10000) | Next |
|---|---:|---:|---:|---:|
| C1 | 270,000,000,000 | tdiv(2.7e15, 1.07e12) = 2523 | tdiv(-523 x 2500, 10000) = tdiv(-1307500, 10000) = -130 | 2393 |
| C2 | 200,000,000,000 | 1869 | tdiv(131 x 2500, 10000) = 32 | 1901 |
| C3 | 300,000,000,000 | 2803 | tdiv(197 x 2500, 10000) = 49 | 2852 |
| C4 | 300,000,000,000 | 2803 | 49 | 2852 |
| sum | 1,070,000,000,000 | 9998 | | 9998 -> residual +2 to C3 (tie with C4, lowest index) |

   Final shares: **[2393, 1901, 2854, 2852]**, sum = 10000.
4. Revenue, profit, valuation:

| | Rev = bp(102000, S) | Pi = bp(Rev, M) | PiBar = tdiv(6000 Pi + 4000 PiPrev, 10000) | V = max(15000, 12 PiBar) |
|---|---:|---:|---:|---:|
| C1 | 244,086,000/1e4 = 24408 | 29,289,600/1e4 = 2928 | (17,568,000 + 16,000,000)/1e4 = 3356 | 40272 |
| C2 | 193,902,000/1e4 = 19390 | 21,329,000/1e4 = 2132 | (12,792,000 + 12,000,000)/1e4 = 2479 | 29748 |
| C3 | 291,108,000/1e4 = 29110 | 46,576,000/1e4 = 4657 | (27,942,000 + 24,000,000)/1e4 = 5194 | 62328 |
| C4 | 290,904,000/1e4 = 29090 | 52,362,000/1e4 = 5236 | (31,416,000 + 26,400,000)/1e4 = 5781 | 69372 |

5. Cashflow:
   - C1 controlled: tdiv(2928 x 2, 3) = 1952.
   - C2 minority: bp(2132, 2500) = 533, then tdiv(533, 3) = 177.
6. Interest: bp(5000, 400) = 200.
7. Retainers: none.
   - cash = 4800 + 1952 + 177 - 200 = **6729**.
8. Margin check:
   - Collateral = tdiv(40272 x 2, 3) + tdiv(29748 x 1, 3) = 26848 + 9916 = 36764. D_max = 18382.
   - debt 5000 <= 18382 and cash >= 0, so no call.

**Phase 6:**
- excess 0 (S_ctrl = 2393). stanceH = 3. cooling = 3. Heat = 5 + 0 + 3 - 3 = **5**.
- No offices. Indictment no. DOJ p = 200 x max(0, 5 - 60) = 0. The draw is still consumed (RNG draw #12).
- Tenure 0. q = 2.

**End of Q1:**
- cash 6729, debt 5000, Inf 19, Heat 5, equity 26848 + 9916 = 36764.
- Net worth 38493 vs 52000 at Q0. The fall comes from:
  - 3000 event fee and 4000 lobby (sunk into Influence);
  - the seat premium: paid 13200 for 9916 of equity;
  - Predatory cutting C1 from V 48000 to 40272.
- This shows Predatory and takeovers are investments, not free value.

**Recomputed under v2.1 defaults** (by hand from the code formulas; not pinned by a test). Synergy is 0 with one controlled firm, so margins, shares, Rev, Pi, PiBar and V are unchanged. Only these lines differ:

| Step | v2.0 | v2.1 | Why |
|---|---:|---:|---|
| Q0 D_max = bp(32000, LTV) | 16000 | 19142 | LTV 5982 |
| Phase 3 C2 seat 1 = bp(12000, seat1 mult) | 13200 | 13215 | 11013 |
| cash after Phase 3 | 4800 | 4785 | |
| cash after settlement (4785 + 1952 + 177 - 200) | 6729 | 6714 | |
| D_max after settlement = bp(36764, LTV) | 18382 | 21992 | LTV 5982 |
| Heat = 5 + 0 + 3 - cooling | 5 | 4 | cooling base 4 |
| Net worth at end of Q1 (cash + equity - debt) | 38493 | 38478 | |

## 8. Balance arithmetic

### 8.1 Takeover payback and leverage (C2 at Q0 values, all others Standard)

| Quantity | v1 | v2.0 | v2.1 (recomputed) |
|---|---:|---:|---:|
| Control cost (seats 1 + 2) | 12000 + 15000 = 27000 | 13200 + 16800 = 30000 | 13215 + 16080 = 29295 |
| Equity gained | 2/3 x 36000 = 24000 | 24000 | 24000 |
| Premium (cost - equity) | 3000 | 6000 | 5295 |
| Cash per qtr from C2 | 3000 (100%) | tdiv(3000 x 2, 3) = 2000 | 2000 |
| Synergy cash per qtr | +500 bp x (20000 + 20000) = 2000 (100%) | +200 bp x 40000 = 800, x 2/3 = 533 | +100 bp x 40000 = 400, x 2/3 = 266 |
| Total extra cash per qtr | 5000 | 2533 | 2266 |
| Unlevered cash payback | 27000 / 5000 = 5.4 q | 30000 / 2533 = 11.8 q | 29295 / 2266 = 12.9 q |
| Interest if fully borrowed (400 bp) | 1080 | 1200 | 1171 |
| Premium recovery, levered | 3000 / 3920 = 0.8 q ("about one quarter") | 6000 / 1333 = 4.5 q | 5295 / 1095 = 4.8 q |
| D_max increase | 1.5 x 24000 = 36000 (> cost: spiral) | 0.5 x 24000 = 12000 (< cost: needs 18000 own cash) | 0.5982 x 24000 = 14356 (< cost: needs 14939 own cash) |

Two more costs apply: takeover Heat (v2.0: +12, worth 12000 of score unless cooled in 4 quarters at 3; **v2.1: +15, worth 3000 of score unless cooled in 4 quarters at 4**), and the C2 margin under player spillover if C1 is Predatory. Start capacity: v2.0 cash 20000 + D_max 16000 = 36000; **v2.1 20000 + 19142 = 39142**. Either is enough for exactly one Q1-Q2 takeover of C2, with nothing left for C3 (PB 72000: seats 1 + 2 = 26400 + 33600 = 60000 in v2.0; 26431 + 32160 = 58591 in v2.1) until cash builds up.

Note (diagnosis RC3): because the score counts equity, the real break-even of a takeover is the premium, not the cash payback. Over a full run a Q1 C2 takeover held at Standard is worth roughly +37000 over passive play (v2.0 estimate), which is why "take C2 and hold" (sentinel e) is the benchmark that M5 guards.

**v2.1 conglomerate example** (C1 + C2 + C3 controlled, n = 3): each controlled firm gets +100 x 2 + 400 x 1 = **+600 bp**. On about 70000 of controlled revenue that is about 4200 profit per quarter, or about 2800 cash per quarter at 2/3, and about 2/3 x 12 x 4200 = 33600 of equity (before growth). At n = 2 the same firms would get +100 bp each. This is the reward that makes the 3-firm monopoly the high-ceiling line; its price is the Heat in 8.3.

### 8.2 Market share trajectories (one firm always Predatory, rivals Standard, real-valued approximation)
Recurrence for a firm with baseline b: `s' = (1 - lambda) x 1.35 s / (1 + 0.35 s) + lambda x b`.

| Quarter | 0 | 1 | 2 | 3 | 4 | 6 | 8 | 10 | 12 | Equilibrium |
|---|---|---|---|---|---|---|---|---|---|---|
| v1 (lambda = 0), b = 20% | 20.0 | 25.2 | 31.3 | 38.1 | 45.4 | 60.2 | 73.4 | 83.4 | 90.2 | 100 |
| v2 (lambda = 0.25), b = 20% | 20.0 | 23.9 | 27.4 | 30.3 | 32.7 | 36.3 | 38.7 | 40.1 | 41.0 | 42.3 |

- The v2 Q1 value of 23.9% matches the integer worked example (2393 bp).
- Equilibrium, from solving `s = 0.75 x 1.35 s / (1 + 0.35 s) + 0.25 b`, i.e. `0.35 s^2 - (0.0125 + 0.0875 b) s - 0.25 b = 0`:
  - b = 20% (one firm): s = 42.3%.
  - b = 40% (C1 + C2 as a block, both Predatory): s = 60.7%.
  - b = 70% (C1 + C2 + C3): s = 82.0%.
- Gouge, b = 20%: `s = 0.75 x 0.8 s / (1 - 0.2 s) + 0.05` gives s = 13.0%.
- These ignore AI reactions (C3 turns Predatory below 2500) and events. The simulator must report actual paths.
- **v2.1: unchanged.** No share-model constant (lambda, stance weights, margin mods) was tuned. Measured integer path in calibration mode (`reports/r09-new-defaults`, identical on held-out `r08`): Q4 32.78%, Q8 38.78%, Q12 41.12% vs the table's 32.7 / 38.7 / 41.0 (deltas +0.08 / +0.08 / +0.12 pp; M6 PASS). The conglomerate term does not enter calibration (one controlled firm).
- Profit check, one firm at 20% base margin, as % of pool:

| Stance | Calculation | % of pool |
|---|---|---:|
| Standard | 20% x 20% | 4.00 |
| Predatory, Q1 | 23.9% x 12% | 2.87 |
| Predatory, equilibrium | 42.3% x 12% | 5.08 |
| Gouge, Q1 | share 17.5%: raw 0.16 / 0.96 = 16.7%, then 0.75 x 16.7 + 5 = 17.5; 17.5% x 30% | 5.25 |
| Gouge, equilibrium | 13.0% x 30% | 3.90 |

  Predatory pays only after several quarters, and Gouge only short term. Neither dominates Standard on its own, which is the intent.

### 8.3 Net Heat per quarter for three postures (steady state, before PR/Quash/events)

v2.0 table (slope 50, cooling 3/5, takeover +12):

| Posture | S_ctrl | excess | stanceH | cooling | Action Heat (avg) | Net per qtr |
|---|---:|---:|---:|---:|---:|---:|
| Conservative: C1 Standard only | 2000 | 0 | 0 | -3 | 0 | **-3** (Heat 5 -> 0 by Q2) |
| Political Capture: C1 + C2 Standard, Regulator held, Audit every other qtr | 4000 | 0 | 0 | -5 | +4 | **-1** (plus one-off +12 takeover) |
| Political, Audit every qtr | 4000 | 0 | 0 | -5 | +8 | **+3**: from 7 after takeover, reaches 37 at Q12 (7 + 3 x 10) |
| Aggressive: C1 + C2 + C3, all Predatory, at equilibrium | 8200 | tdiv(4200 x 50, 10000) = 21 | +9 | -3 | 0 | **+27**: 100 in about 2-3 qtrs from 40 |
| Aggressive: C1 + C2 + C3 Standard (S = 7000) | 7000 | 15 | 0 | -3 | 0 | **+12** |
| Aggressive Standard + Regulator + PR every other qtr | 7000 | 15 | 0 | -5 | -4.5 | **about +5.5**: from 36 (after 2 takeovers) to 100 in about 12 qtrs |

**v2.1 table (recomputed; slope 77, cooling 4/6, takeover +15):**

| Posture | S_ctrl | excess | stanceH | cooling | Action Heat (avg) | Net per qtr |
|---|---:|---:|---:|---:|---:|---:|
| Conservative: C1 Standard only | 2000 | 0 | 0 | -4 | 0 | **-4** (Heat 5 -> 0 by Q2) |
| Political Capture: C1 + C2 Standard, Regulator held, Audit every other qtr | 4000 | 0 | 0 | -6 | +4 | **-2** (plus one-off +15 takeover) |
| Political, Audit every qtr | 4000 | 0 | 0 | -6 | +8 | **+2**: from 7 after takeover, reaches 27 at Q12 (7 + 2 x 10). The v2.1 Political bot does not audit (Appendix A) |
| Aggressive: C1 + C2 + C3, all Predatory, at equilibrium | 8200 | tdiv(4200 x 77, 10000) = 32 | +9 | -4 | 0 | **+37** |
| Aggressive: C1 + C2 + C3 Standard (S = 7000; the `aggressive_v4` posture) | 7000 | tdiv(3000 x 77, 10000) = 23 | 0 | -4 | 0 | **+19**: from 35 (5 + 2 x 15) DOJ risk starts within about 2 qtrs |
| Aggressive Standard + Regulator + PR every other qtr | 7000 | 23 | 0 | -6 | -4.5 | **about +12.5**: from 35 to 100 in about 5 qtrs |

Reading (v2.1):
- A Conservative player can never reach 100.
- A Political player (C1 + C2) has zero monopoly excess and stays far below 50 unless they over-use Audit.
- A 3-firm monopoly at 70% or more is a fast clock: about +19 per quarter at Standard, versus +12 in v2.0. It is survivable only with relief: PR, the capped Quash (-30 total per run), and above all Divestiture (-10 Heat each). DOJ starts at Heat 61 (71 with AG) at 3% per point. In measurement the v2.1 Aggressive bot is divested at least once in about 85% of runs but indicted in only about 4-5% (section 9.5). Divestiture, not Indictment, is the normal price of the monopoly line.

Event Heat is excluded from the table above. If a player takes every Heat-adding option, the total is 10 + 3 + 8 + 8 + 6 + 7 + 5 + 4 = 51 per run. So even a Conservative player who picks the Heat-adding option on every card stays below 100.

## 9. Acceptance tests

All tests run against both the Python reference (`pytest`) and Swift (`swift test`). Commands are proposals: `python -m pytest tests/` in `tools/mve_ref/` and `swift test` in `Packages/MVEEngine/`. Section 9.4 holds the targets as finally judged; section 9.5 holds the measured results (v2.1).

**Configuration presets (v2.2).** `tools/mve_ref/config.py` has two presets: `DEFAULT` (the v2.1 tuned values plus `reinforce_gain` 10) and `SPEC_V2` (the v2.0 values: synergy 200, seats 11000/14000/10000, retainers 1500/2500/3000, Heat weight 1000, DOJ slope 200, monopoly slope 50, takeover Heat 12, cooling base 3, LTV 5000, conglomerate 0, and **`reinforce_gain` 25, pinned explicitly** so that the class default cannot leak into it). The spec-pinned tests (U1-U18, settlement/engine/heat/office/event tests, property tests, frozen-bot seed-1 hashes) build their state from `SPEC_V2`, so their expected values below are **v2.0 values** and are unchanged. Golden files: `tools/mve_ref/golden/` is generated under the v2.2 defaults (byte-identical to the v2.1 set, since no golden bot Reinforces); `tools/mve_ref/golden_spec_v2/` archives the v2.0 set (`golden.py --spec-v2`). A Swift port must pass both: U-tests on a `SPEC_V2` config and P8 parity on both golden sets.

### 9.1 Formula unit tests (exact expected values; v2.0 values, run on `SPEC_V2`)

| ID | Input | Expected |
|---|---|---|
| U1 | `tdiv(-1307500, 10000)` | `-130`. Python `//` would give -131 and fails this test |
| U2 | Monopoly excess at S_ctrl = 6000 / 4000 / 4099 / 10000 | 10 / 0 / 0 / 30 |
| U3 | Lobby dI: X = 4000, 10000, 20000 at Heat 5. Then X = 15000 at Heat 50 (Xe = 10000) | 9, 15, 21 (isqrt 450). Then 15 |
| U4 | Start table | shares sum 10000; Pi [4000, 3000, 6000, 6600]; V [48000, 36000, 72000, 79200]; C1 equity 32000; D_max 16000 |
| U5 | C2 seat prices at Q0 | seat 1 = 13200; seat 2 = 16800 (20400 at Heat >= 50); seat 3 = 12000 + 15 Inf; seat 1 while audited = bp(13200, 8500) = 11220 |
| U6 | C3 seat prices at Q0 | 26400 / 33600 / 24000 |
| U7 | C3 cheap-seat exploit: force V_C3 = 15000 with Rev_C3 = 29110 | Fund = 12 x bp(29110, 2000) = 12 x 5822 = 69864. Seat 1 = bp(tdiv(69864, 3), 11000) = bp(23288, 11000) = 25616, **not** 5500 |
| U8 | Section 7 fixture, full Q1 | shares [2393, 1901, 2854, 2852]; Pi [2928, 2132, 4657, 5236]; V [40272, 29748, 62328, 69372]; cash 6729; debt 5000; D_max 18382; Inf 19; Heat 5 |
| U9 | DOJ p_bp (A = 0) at H = 60, 61, 75, 99; (A = 10) at H = 75, 85 | 0, 200, 3000, 7800; 1000, 3000 |
| U10 | DOJ hit boundary at H = 80, A = 0 (p = 4000), injected r | r = 3999 -> divestiture, Heat -10, DivestLock 4. r = 4000 -> nothing |
| U11 | Quash x 4 in separate quarters | Heat -15, -10, -5, then the 4th is rejected. Subsidy: 3rd use rejected |
| U12 | PR used 6 quarters running | -15, -12, -9, -6, -3, -3 |
| U13 | Margin call (see the setup below) | Sells C2 seat (8400), then C1 seat 2 (11200), then C1 seat 1 (11200). Final: no seats, debt 0, cash 800, **not** bankrupt |
| U14 | U13 with debt 40000 | After 3 sales and sweeps: debt 9200, cash 0, no seats. **Bankruptcy** |
| U15 | Loyalty: reinforce at 90 | 100 (cap). Same under v2.2 (gain 10: 90 + 10 = 100, hand check; the test runs on `SPEC_V2`, gain 25) |
| U16 | Loyalty: retainer paid, S_ctrl 5100 (counter-lobby), start 70 | 60 after the quarter (decay 0, counter-lobby -10) |
| U17 | Seat order | `buySeat(C1)` with 2 seats held buys seat 3 (requires 15 Inf). There is no action that targets a seat index |
| U18 | SplitMix64 | seed 0 first output == `0xE220A8397B1DCDAF` (confirm). Python == Swift for the first 1000 outputs of seeds 0, 1, 2^63. `bounded` threshold t for n = 10000 equals 1616 (2^64 mod 10000) |
| U19 | Float lint | `grep -rE "Double\|Float\|sqrt\(" Packages/MVEEngine/Sources` returns 0 matches |

U13 setup:
- Player holds C1 seats 1-2 (V = Vc = 48000) and C2 seat 1 (V = Vc = 36000).
- cash 0, debt 30000.
- Collateral = 32000 + 12000 = 44000, so D_max = 22000.

**The same inputs under v2.1 defaults** (recomputed by hand; not pinned by a test, which is optional to add):

| ID | v2.1 expected |
|---|---|
| U2 | 15 / 0 / 0 / 46 (slope 77) |
| U4 | D_max 19142 (other values unchanged) |
| U5 | seat 1 = 13215; seat 2 = 16080 (20400 at Heat >= 50, unchanged); seat 3 = 11940 + 15 Inf; seat 1 audited = bp(13215, 8500) = 11232 |
| U6 | 26431 / 32160 / 23880 |
| U7 | seat 1 = bp(23288, 11013) = 25647 |
| U8 | shares, Pi, V unchanged; cash 6714; debt 5000; D_max 21992; Inf 19; Heat 4 (see section 7) |
| U9 | (A = 0) H = 60, 61, 75, 99 -> 0, 300, 4500, 10000 (cap); (A = 10) H = 75, 85 -> 1500, 4500 |
| U10 | H = 80, A = 0: p = 6000; r = 5999 hits, r = 6000 does not |
| U13 / U14 | Unchanged outcomes: D_max 26320 -> 19142 -> 9571 after each sale, same three sales; U13 ends cash 800, debt 0, not bankrupt; U14 ends debt 9200, cash 0, Bankruptcy |
| others | unchanged |

### 9.2 Property tests (10,000 random-legal-action games, random seeds)
- P1: after every settlement, the share sum is 10000 and every share is >= 1.
- P2: Heat >= 0. A run never continues after a Heat phase that ended with Heat >= 100.
- P3: Influence and Loyalty stay in [0, 100]. Quash uses <= 3 and Subsidy uses <= 2.
- P4: after every settlement of a live run, debt <= D_max and cash >= 0.
- P5: player seats in each firm form a prefix (<= 3). Controlled if and only if seats >= 2.
- P6: **termination.** Every game ends in `runOver` within 12 quarters. Actions per quarter are <= 1 + 16 + 2 + 2. RNG draws = 11 + quarters completed. Margin loop iterations <= 25.
- P7: determinism. The same seed and action list give an identical state hash. Saving at a random phase, then loading (replay), gives an identical hash.
- P8: parity. Python and Swift golden JSONL are identical for seeds 1..200 x 3 scripted bots.

### 9.3 Scripted bots (deterministic policies used by 9.4)
**v2.2 roles (v2.1 in brackets).** Section 9.4 judges three roles. The bots that fill them (`--main` default in `montecarlo.py`, `report.DEFAULT_MAIN`) are:
- **Conservative role:** `conservative` (the v2.0 policy below, unchanged).
- **Political role:** `political_v3` (`political_v2` in v2.1; PO decision 14).
- **Aggressive role:** `aggressive_v5` (`aggressive_v4` in v2.1; PO decision 15).

`political_v2` and `aggressive_v4` stay in `--bots full` as frozen, reported, unjudged bots, and the old trio stays reachable with `--main conservative,political_v2,aggressive_v4`. The M5 sentinels are `sentinel_a` to `sentinel_f`. The v2.0 `political` and `aggressive` bots below are kept frozen as reference bots (the frozen `aggressive` is still used by M3's brake check). Every bot is described in Appendix A. The v2.0 policies follow, unchanged, for reference.

- **Conservative:**
  - Never borrows. C1 Standard.
  - Buys a minority seat when cash >= price + 10000.
  - PR when Heat >= 40.
- **Political Capture:**
  - Lobby, then capture Regulator first, then AG, then Senate.
  - Takes control of C2 when affordable within LTV.
  - Retainers on. Standard stances.
  - Audit when Heat <= 40. Quash when Heat >= 55. Subsidy when Heat <= 35.
- **Aggressive Monopoly:**
  - Borrows to D_max and takes control of C2, then C3, then C4 as soon as affordable.
  - Predatory while S_ctrl < 6000, else Standard.
  - PR when Heat >= 60.
- **Degenerate sentinels:**
  - (a) Always-Gouge C1.
  - (b) Always-Predatory C1, no takeovers.
  - (c) Max-borrow-and-hold.
  - (d) Subsidy + Quash every possible quarter.

### 9.4 Monte Carlo targets (1,000 paired seeds; v2.2 wording as judged by `tools/mve_ref/report.py`)

Roles: C = Conservative role (`conservative`), P = Political role (`political_v3`), A = Aggressive role (`aggressive_v5`). "Of 3" means the three role bots only (sentinels excluded). Ties count as first/highest/lowest for every tied bot. Lost runs score min(0, S) (6.11) and are included in every score statistic. Survival = neither indicted nor bankrupt. All comparisons are integer (for example 100 x C <= 80 x P).

| ID | Target (v2.2, final) | Source |
|---|---|---|
| M1 | (i) C survival >= 98%. (ii) C P90 is the lowest of 3, and C max is the lowest of 3. (iii) C median is between 50% and 80% of P median, inclusive | PO decisions 2, 7 |
| M2 | (i) P median is the highest of 3. (ii) P survival >= 90%. (iii) P P10 >= C P10 | unchanged from v2.0 |
| M3 | (i) A P90 > C P90 (strict). (ii) A max is the highest of 3. (iii) A loss rate (indicted + bankrupt) <= 20% **and** A bottom-decile mean < C bottom-decile mean (bottom decile = the lowest ceil(n/10) final scores of that bot, mean by integer tdiv; **PO decision 16**; the P10 comparison A P10 < C P10 is kept as an informational row outside the 7 verdict rows). (iv) The frozen v2.0 `aggressive` bot has loss rate >= 10% (brake check; it must be in the run set). (v) A runs with >= 1 Divestiture >= 20% (no upper bound). (vi) A runs with >= 1 margin-call sale >= 5%. (vii) A bankruptcy <= 10% | PO decisions 7, 11, 16 |
| M4 | (i) No role bot is first on all 6 of {mean, median, P10, P90, max, survival}. (ii) P and A are each first on at least 1 of the 6 (C exempt). (iii) Paired seeds: P and A each have the top score on >= 5% of seeds (C exempt) | PO decisions 7, 10, 11 |
| M5 | Every sentinel `sentinel_a` .. `sentinel_f` has median <= 1.10 x P median | PO decision 3 (adds e), decision 8 (adds f) |
| M6 | Calibration mode (AI reactions and events off): a firm that is always Predatory follows section 8.2 within +/-1.0 percentage points at Q4, Q8 and Q12. Integrity: the path is seed-independent and C1 control is never lost. M6 is a correctness check, never a tuning target | unchanged, plus the integrity row |

What changed from v2.0 and why (short):
- M1 "median >= 52000" tested nothing (passive play reaches about 95000), and "lowest mean" required Aggressive to out-earn riskless play despite its losses. v2.1 defines the safe role by a low ceiling (P90, max) and a median band relative to Political, so engaging with the game pays but safe play is not a trap.
- M3 "indictment 10-30%" measured how reckless one bot is. v2.1 bounds the Aggressive role's losses and requires a real downside (v2.1: P10 below Conservative; **v2.2: bottom-decile mean below Conservative**, because with `aggressive_v5` the 2-3% loss tail sits under the 10th percentile and A P10 landed 0.40-0.63% above C P10 (r12/r13) while A's bottom-decile mean was far below C's), and keeps the brake check on the reckless frozen bot. "Highest P90" became "P90 above Conservative" because Political's P90 stayed above every Aggressive line tested without switching the Heat brake off.
- M4 Conservative rows: Political's P10 sits above Conservative's max, so Conservative can almost never top a seed. Requiring that conflicted with M1(iii) and M2(iii).

Knobs. If a target fails, tune one knob at a time and record the change in `tools/mve_ref/TUNING_LOG.md` (engine plan D11), not in this file. The tunable set and its v2.1 values (v2.0 in brackets):
- lambda 2500 (2500)
- LTV 5982 (5000)
- seat multipliers 11013 / 13400 / 9950 (11000 / 14000 / 10000)
- synergy 100 (200)
- conglomerate 400 (none; added by PO decision 8, range 0-3000)
- retainers 2310 / 3850 / 4620 (1500 / 2500 / 3000)
- DOJ slope 300 (200) per point
- Heat score weight 200 (1000)
- Reinforce gain 10 (25; whitelisted in the harness with range 0-50 by PO decision 14, default adopted by PO decision 17)
- Predatory margin mod -800 (-800)
- monopoly slope 77 (50), takeover Heat 15 (12), cooling base 4 (3): added by PO decision 6
- interest 400 / 600 bp (unchanged; harness-whitelisted after spec risk 3)

Tuning constraints the PO set (decision 7), so the v2 design intent survives: synergy <= 400, seat multipliers within +/-5% of v2.0, monopoly slope >= 35, cooling base 3-4, takeover Heat >= 10.

### 9.5 Balance status (v2.2, measured)
Sources: `tools/mve_ref/reports/r14-bd/report.md` (seeds 1-1000) and `tools/mve_ref/reports/r15-bd-heldout/report.md` (held-out seeds 1001-2000), both `reinforce_gain=10` with the role trio `conservative` / `political_v3` / `aggressive_v5` and `--bots full`; `reports/br02/report.md` (best response). **M1-M6 all PASS on both seed sets** (r14-bd and r15-bd-heldout: M1 4/4, M2 3/3, M3 7/7, M4 4/4, M5 6/6, M6 4/4). Scores in k; start net worth is 52000. The same numbers come out of a no-flag `montecarlo.py` run under the v2.2 defaults (`reports/r16-defaults`, `reports/r17-defaults-heldout`; see `TUNING_LOG.md`).

| Bot (role) | Seeds | Mean | Median | P10 | P90 | Max | Bottom-decile mean | Survival | Indicted | Bankrupt | >= 1 Divest | >= 1 Margin sale | Top-score share |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `conservative` (C) | 1-1000 | 94409 | 95027 | 90794 | 97080 | 99020 | 89340 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | 0.0% |
|  | 1001-2000 | 94285 | 94847 | 90549 | 97026 | 98714 | 89439 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | 0.0% |
| `political_v3` (P) | 1-1000 | 161991 | 162540 | 155922 | 167255 | 170192 | 153622 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | 51.9% |
|  | 1001-2000 | 161720 | 162267 | 155800 | 167007 | 170273 | 153569 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | 51.6% |
| `aggressive_v5` (A) | 1-1000 | 147500 | 156765 | 91364 | 192787 | 224839 | 55458 | 97.2% | 2.8% | 0.0% | 58.0% | 15.1% | 48.1% |
|  | 1001-2000 | 148504 | 155531 | 90907 | 194563 | 220877 | 59493 | 97.7% | 2.3% | 0.0% | 57.0% | 14.1% | 48.4% |
| frozen `aggressive` (brake check) | 1-1000 | 13081 | 14057 | -9170 | 35795 | 51622 | -11976 | 83.1% | 1.4% | 15.5% | 59.1% | 62.7% | - |
|  | 1001-2000 | 12088 | 13220 | -9528 | 31107 | 57044 | -11744 | 82.8% | 1.0% | 16.2% | 55.0% | 69.2% | - |
| `sentinel_e` (C2 hold) | 1-1000 | 120210 | 121257 | 114516 | 124261 | 126538 | 112641 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | - |
|  | 1001-2000 | 120057 | 120984 | 114271 | 124232 | 126282 | 112463 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | - |
| `sentinel_f` (C2 + C3 hold) | 1-1000 | 122079 | 131129 | 75979 | 150823 | 160506 | 59960 | 99.7% | 0.3% | 0.0% | 51.4% | 15.2% | - |
|  | 1001-2000 | 123772 | 131493 | 79374 | 151240 | 162871 | 63631 | 99.6% | 0.4% | 0.0% | 51.5% | 12.6% | - |
| `political_v2` (frozen, unjudged) | 1-1000 | 127398 | 128778 | 116387 | 137175 | 146542 | 107553 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | - |
|  | 1001-2000 | 127182 | 128654 | 116252 | 136994 | 146035 | 106114 | 100.0% | 0.0% | 0.0% | 0.0% | 0.0% | - |
| `aggressive_v4` (frozen, unjudged) | 1-1000 | 94376 | 98074 | 76181 | 115412 | 167169 | 35036 | 95.0% | 5.0% | 0.0% | 84.6% | 9.4% | - |
|  | 1001-2000 | 96426 | 98241 | 79118 | 119078 | 171120 | 45610 | 96.4% | 3.6% | 0.0% | 89.1% | 6.1% | - |

Sentinels a-d have medians 54023-86196 (r14, r15), far under the M5 cap of 1.10 x 162540 = 178794 (r14) and 1.10 x 162267 = 178494 (r15). M6 deltas are +0.08 / +0.08 / +0.12 pp on both sets. The informational row "A P10 vs C P10" reads A=91364 vs C=90794 (r14) and A=90907 vs C=90549 (r15), so A P10 is slightly above C P10; the judged M3 row is now the bottom-decile mean (A 55458 / 59493 vs C 89340 / 89439).

The ladder holds for the scripted bots: Conservative is a safe, low-ceiling floor (58.5% of the Political median); Political has the best median, P10 and survival; Aggressive has the highest P90 and max (192787 / 224839) with a real tail (2.3-2.8% loss, bottom-decile mean 55458 / 59493, about 57-58% of runs divested at least once, 14-15% with a margin-call sale).

**Best-response check (BR02, `reports/br02`, `reinforce_gain=10`, roles `conservative` / `political_v3` / `aggressive_v5`, validate seeds 1001-1500): AMBER, not RED.** Fired: AMB-1 and AMB-3 (verdict line "BR01: AMBER (AMB-1, AMB-3)"). The best exploit found (genome `85793c1928ca017d`, objective max_median; Senate with retainer, early extra takeovers, borrowing and repay, subsidy, quash and audit levers) has validate median 176130 = **108.7% of `political_v3`** (161955), P90 113.7% and mean 105.5% of P; survival 100%, no loss. RED-1 (>= 110% of P median) does not fire, 1.3 points short. The same genome is 136.6% of the frozen `political_v2` (informational skill gap). AMB-3 breadth: ablating seat 3 costs 31709 (17.9% of the train median) and ablating offices costs 43631 (24.6%), so the best line leans on several levers at once.

**Yardstick caveat (added after the FX5 holistic review).** BR02's AMBER is not evidence that the economy became harder to exploit. BR01's best exploit had validate median 164632 (RED against `political_v2`); BR02's best exploit has 176130, which is higher, under `reinforce_gain` 10. The verdict moved from RED to AMBER because the Political reference moved from `political_v2` (validate median 129296) to `political_v3` (161955); against `political_v2` the BR02 exploit is 136.6%. Also, `aggressive_v5` is the BR01 search genome `dfbbc2a4adfef001`, so the Aggressive reference is itself search-derived. Treat M1, M3 and M4(iii) as descriptions of the scripted bots, and judge future best-response results on absolute medians, not ratios to a reference that has moved.

**Caveats (read before treating this as "balanced"):**
1. **Mostly scripted bots.** Every Monte Carlo number comes from fixed deterministic policies; BR02 is one bounded search (42,320 seed-games), not proof that nothing stronger exists. Human players will not play these policies.
2. **The best exploit is close to the line.** Median 108.7% of Political against the RED-1 line at 110%; its P90 (189926) is within 1.1% of the RED-3 line (115% of P P90 167013 = 192065; 189926 / 192065 = 98.9%, hand arithmetic). The margin is thin and a small economy change could push it into RED. Re-run with `bestresponse/search.py ... --scale 1000` (see `docs/plutocracy-br01-fix-plan.md`) before changing offices, Reinforce, Subsidy or lobbying.
3. **Thin M2 margin.** Political median is above Aggressive's by only 3.7% (162540 vs 156765) on 1-1000 and 4.3% (162267 vs 155531) held-out; M2(i) passes but a small Aggressive improvement would flip it.
4. **`sentinel_f` (passive C2 + C3 hold, no PR) median 131129 is 80.7% of Political's** (131129 / 162540; M5 cap 110%), so M5 is no longer a thin row. `aggressive_v5` median is 156765, about 1.65x Conservative's (95027), which fixes the v2.1 "Aggressive median is about Conservative's" caveat.
5. **Divestiture is the normal cost of the monopoly line** (57-58% of Aggressive runs); indictment is 2.3-2.8% and bankruptcy 0%.
6. **Post-hoc choices.** The M3 bottom-decile row (PO decision 16) was chosen after seeing r12/r13; the role bots `political_v3` and `aggressive_v5` were chosen after FX3/FX3b screens on seeds 1-200 and judged on 1-1000 and 1001-2000. Held-out seeds keep every verdict.

## 10. Risks
1. **Balance is verified for scripted bots and one bounded best-response search** (v2.2; v2.1 said scripted bots only). M1-M6 pass on 1000 + 1000 held-out seeds, and BR02 is AMBER, not RED (best exploit median 108.7% of `political_v3`; see 9.5): the exploit sits 1.3 points under the RED-1 line, its P90 is within 1.1% of the RED-3 line, the best line spreads across several levers (AMB-3, offices -24.6%), and M2 is thin (Political median 3.7% above Aggressive). Recommended next check: a human playtest before balance is called final. The v2.0 worry here (offices too slow for Political) was confirmed by r00 and fixed by bot policy (`political_v2`: Regulator then Senate, no Audit) plus the Heat-weight cut, not by cheaper offices.
2. **Mean reversion toward the starting share** may feel like rubber-banding: a Standard monopoly decays 25% toward baseline per quarter. It must be communicated in the UI ("customers drift back") or the reversion target changed (see open question 3).
3. **Valuation is still cheap** (12x quarterly profit, so equity yields about 8.3% per quarter against 4% interest). Leverage stays positive-carry. The cap is the LTV, not the yield; v2.1 raised LTV to 59.82%, which loosens it. Runaway P90 did not appear (the opposite problem did), but if it does, raise interest or lower LTV before touching the multiple, because the multiple drives the start table. LTV must stay below the 70% forced-sale rate (6.6).
4. **Truncation parity:** Python `//` and Swift `/` differ on negatives (U1). The single most likely source of golden-file drift.
5. **RNG test vector** (U18) was quoted from memory. v2.1: the Python reference asserts seed 0 -> `0xE220A8397B1DCDAF` and stores the first 1000 outputs of seeds 0, 1, 2^63 as a fixture. The Swift port must still match that fixture.
6. **Residual-to-largest-share rounding** slightly favours the biggest firm (at most about 3 bp per quarter). Acceptable, but a largest-remainder method is the fallback if players notice.
7. **IP and naming** (section 3) are a launch blocker, not a tuning issue.
8. **Session length** (8-15 min first run) is an estimate. Validate it with 5+ playtesters before marketing copy.
9. **The Aggressive fantasy is narrow (v2.1).** Predatory never paid within 12 quarters in any tested line. The v2.1 role bot (`aggressive_v4`) that passed played Standard, bought two firms and used PR; in v2.2 `aggressive_v5` plays Standard to Q10, then Gouges every controlled firm from Q11 (a late squeeze, still no Predatory). A player who plays "Predatory monopolist" does much worse (the frozen `aggressive` bot, Predatory with idle debt, has a median of about 14000). See open question 7.
10. **Divestiture is the normal Aggressive outcome** (about 85% of runs). If it feels like a punishment rather than part of the plan, players may read the monopoly line as a trap. The UI must frame it (for example a forced sale with the -10 Heat relief shown).
11. **Two presets to maintain.** Spec-pinned tests run on `SPEC_V2` while the game ships `DEFAULT`. A Swift port can pass every U-test and still ship wrong numbers if it pins the wrong preset. P8 parity against `golden/` (v2.2; identical bytes to v2.1) is the guard. `SPEC_V2` pins `reinforce_gain` 25, `DEFAULT` has 10.

## 11. Open questions for product owner
1. **Title:** which distinct name replaces "Plutocracy Mobile"? A trademark search is needed before TestFlight. *Still open.*
2. ~~**Lost runs:** should Indictment/Bankruptcy score 0, or a fraction such as 25% of net worth?~~ **Resolved in v2.1:** a lost run scores min(0, S at the moment of loss) (6.11; PO decision 1).
3. **Reversion target:** should it be each firm's starting share (recommended for the MVE, simplest), or an equal 2500 bp split (more "market forces", but it erodes C3/C4's incumbency)? *Not raised during tuning; the starting share is implemented and M6 is calibrated on it. Treat it as decided unless the PO reopens it; reopening it reopens all of section 9.5.*
4. **Paid unlock scope and price:** a single "Full Game" unlock, at which price point, and is the whole Modern era free? Recommendation: Modern era fully free, one unlock for future eras. *Still open.*
5. **Session promise:** is "a full run in about 10 minutes, resumable" acceptable, or must runs shrink (for example to 8 quarters) to hit a 5-minute claim? *Still open.* Shrinking changes every balance number above and would void the v2.1 tuning (the tuned values assume 12 quarters).
6. **Monetization (section 3):** it was deferred until balance was accepted. With the v2.1 defaults adopted (PO decision 12) it is now **unblocked**: the PO can decide the section 3 model (paid unlock plus optional rewarded ads), together with question 4. *Still open.*
7. **DECISION NEEDED: is the Aggressive profile the intended player fantasy?** As measured in v2.2 (r16-defaults, seeds 1-1000), the `aggressive_v5` role has median 156765, P90 192787 and max 224839 (Political `political_v3`: median 162540, max 170192; Conservative median 95027), survival 97.2%, about 58% of runs divested at least once, 15% with a margin-call sale, and indictment/bankruptcy about 2.8%. The line that works is "buy two firms at Standard, take the third seat late, Gouge from Q11", not Predatory play: the frozen `aggressive` bot, which plays the Predatory-and-monopoly fantasy, has a median of only 14057 (P10 -9170) against the 52000 start. A first-time player who plays that fantasy will lose money. Options:
   - (a) **Accept it as is:** monopoly = lottery ticket with a forced-sale tax. Cheapest; the UI explains divestiture as part of the line.
   - (b) **Make Predatory part of the fantasy:** retune `mod_predatory_bp` (for example -800 -> -400). Recomputes section 8.2 and the M6 targets, and needs a new tuning cycle.
   - (c) **Reduce divestiture frequency** (for example lower the DOJ slope or raise the monopoly floor), accepting a stronger 3-firm hold. M5 (`sentinel_f` already at 1.015x Political) is then at risk.
   - Recommendation: **(a) for the MVE, combined with a best-response check or a playtest** before soft launch. Reopen with (b) only if playtesters find the monopoly line dull.

## Appendix A. Scripted bots (v2.2)
Code: `tools/mve_ref/bots.py`. All bots are deterministic, emit only legal actions and keep a 3000 cash reserve before discretionary spends. Event choices use one of three keys, each comparing the options' resolved deltas: **lowest Heat** (then more cash, then A), **political** (most Influence + Loyalty, then lowest Heat, then more cash), or **aggressive** (most cash, then largest Boost on controlled firms, then lowest Heat). Bots marked "frozen" are kept unchanged so that old reports reproduce.

**Role bots (judged by 9.4; v2.2 roles are `conservative`, `political_v3`, `aggressive_v5`):**
- `conservative` (Conservative role; the v2.0 policy, frozen). Lowest-Heat events. Never borrows; C1 Standard. Buys seat 1 of the cheapest firm where it holds no seat when cash >= price + 10000; never a seat 2. PR when Heat >= 40.
- `political_v3` (Political role, v2.2; PO decision 14; code `bots.political_v3`, reproduced bit-exactly by the preset `bestresponse.genome.POLITICAL_V3`). The natural Political reference: a small rule set a human could state. (1) Takeover: take both seats of C2 from Q1, and re-buy after a divestiture. (2) Finance: each quarter, borrow the exact shortfall needed to buy both missing C2 seats (plus the 3000 reserve) when it fits within D_max; **when both seats do not fit, fall back to the shortfall of one seat** (`bots.py` `political_v3_finance`, `for upto in (len(prices), 1)`); borrow nothing if neither fits. (3) Debt: from Q1, in any quarter that does not borrow, repay debt with every dollar above the 3000 reserve (keeping the price of any still-missing C2 seat). (4) Offices: the Senate only (never Regulator or AG, so no Audit and no Quash). (5) Lobby: while the Senate is unheld, lobby min(2000, cash - 3000 - price of the next C2 seat) per quarter once that is at least the minimum lobby of 1000; capture the Senate as soon as Influence allows. (6) Retainer: on for a held office whenever cash after paying it stays >= 3000. (7) Subsidy: the Senate's Emergency Subsidy in every quarter in which Heat <= 35 (and a use is left). (8) Reinforce: if cash after the cost stays >= 3000, Reinforce the held office with the lowest Loyalty below 60. (9) Standard stances throughout; no PR Spin. (10) Events: choose the option with the highest `cash + 1000 x (Influence + Loyalty) - 200 x Heat` (ties: lower Heat, more cash, option A). Action order within a quarter: capture, seat, lobby, Subsidy, Reinforce, then advance.
- `aggressive_v5` (Aggressive role, v2.2; PO decision 15; code `bots.aggressive_v5`, preset `bestresponse.genome.AGGRESSIVE_V5`; derived from the BR01 finalist `dfbbc2a4adfef001`). (1) Through Q11: take C2 then C3 (2 seats each; skips a firm that is divest-locked; re-buys after a divestiture) when cash after the seat stays >= 3000. (2) Borrow the full shortfall for the target's missing seats within D_max (else the shortfall of one seat), keeping the 3000 reserve; never repay. (3) No seat is bought after Q11. (4) Seat 3 of a controlled firm when Influence >= the seat-3 requirement (15) and the reserve holds. (5) Standard stance on every controlled firm through Q10; from Q11 every controlled firm is set to Gouge (the visible late squeeze). (6) Events: the plain political rule, most Influence + Loyalty, ties lower Heat, more cash, option A (not the priced rule of `political_v3`). (7) PR Spin once per quarter when Heat >= 55, keeping the reserve. (8) No offices, lobbying, retainers, Audit or Quash.
- `political_v2` (frozen, informational "novice Political"; the Political role in v2.1). Political events. Retainers on for held offices only while cash after paying stays >= 3000 (so it can drop a retainer and lose the office). Borrows the C2 shortfall when the takeover fits within D_max and buys C2 seat 1 then seat 2 (usually by Q1-Q2). Captures Regulator, then Senate; AG only when Heat >= 55. Lobbies while an office is still to win: up to 10000 per AP before C2 is controlled, then the free cash split into two lobbies per quarter. **No Audit.** Quash at Heat >= 55; Subsidy at Heat <= 35; Reinforce when Loyalty < 60. Standard stances.
- `aggressive_v4` (frozen, informational; the Aggressive role in v2.1). Aggressive events. Standard stance always. Targets C2, then C3 (never C4; skips a firm it was ever divested from or that is locked). Borrows the full shortfall for the target's missing seats within D_max and never repays. PR when Heat >= 55 (once per quarter). Buys the next target seat when affordable. Nothing else.

**Reference bots (frozen v2.0 policies, section 9.3):** `political` (Audit when Heat <= 40, office order Regulator, AG, Senate) and `aggressive` (borrows to D_max every quarter, Predatory while S_ctrl < 6000, takes C2, C3, C4, PR at Heat >= 60). The frozen `aggressive` is the M3(iv) brake check. `aggressive_v2` (lean borrowing, no seat after Q8, PR at 45) and `aggressive_v3` (v2 plus a late third firm in Q9-Q11) were tuning steps; they are reported but not judged.

**M5 sentinels** (degenerate or minimal policies; each must stay at or below 1.10x the Political median):
- `sentinel_a`: C1 Gouge forever, otherwise passive.
- `sentinel_b`: C1 Predatory forever, otherwise passive.
- `sentinel_c`: borrows to D_max every quarter and holds.
- `sentinel_d`: lobbies and captures AG then Senate, then uses Subsidy and Quash at every legal chance.
- `sentinel_e`: takes C2 (Q1, or Q2) with Political's borrowing rule, then does nothing. The "trivial 2-firm hold" benchmark (diagnosis RC5).
- `sentinel_f`: like e, but takes C2 then C3 and holds both at Standard (no PR). The passive 3-firm hold benchmark for `conglomerate_bp`.

**Running them:** `python3 tools/mve_ref/montecarlo.py --seeds 1-1000 --out DIR` uses the v2.2 defaults, `--bots full` (all 15 bots) and the role trio above; `--bots all` is the original seven v2.0 bots, and `--main conservative,political_v2,aggressive_v4` reproduces the v2.1 role trio.
