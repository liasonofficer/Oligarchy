# Plutocracy MVE Engine: Swift Port Plan (`Packages/MVEEngine`)

Status: DRAFT v1 (planner, Opus, 2026-12-03). Nothing implemented. Rules source: `docs/plutocracy-mve-spec-v2.md` v2.2 ("spec §n"). Reference implementation: `tools/mve_ref/` (Python, "the reference"). Engine plan: `docs/plutocracy-engine-plan.md` ("EP"). This file replaces the EP "Later: Swift port" stub. It is separate from `PLAN.md` (other product).

## 0. Goal
A pure SwiftPM package `Packages/MVEEngine` (no UI) that reproduces the reference engine exactly: `reduce(state, action)`, SplitMix64, `tdiv`/`bp`/`isqrt`, `Config` with the v2.2 defaults and the `SPEC_V2` preset, the 12-card deck, the phase machine, settlement and margin calls, Heat/DOJ/divestiture, offices (capture, retainers, reinforce, powers incl. emergency subsidy and quash), PR, scoring incl. lost-run `min(0, S)`. Proof: U1-U19 on `SPEC_V2`, byte-for-byte replay of `golden/` (600 files, DEFAULT) and `golden_spec_v2/` (600 files, SPEC_V2), a coverage replay set, and integer Monte Carlo stats that match Python.

## 1. Facts found in the survey (they shape the decisions)
- Golden files (`golden.py`): one JSONL line per **accepted** action, keys sorted, no spaces: `V, action, cash, debt, heat, influence, offices[[held,loyalty,retainer_on,tenure]], phase, q, rng_state, seats, shares, state_hash`. No header line: seed comes from the file name (`seedNNN_<bot>.jsonl`), config from the directory. Bots are the frozen trio `conservative, political, aggressive` (`bots.MAIN_BOTS`).
- `state_hash` = sha256 of `json.dumps(to_plain(state), sort_keys=True, separators=(",", ":"))` over the **full** `GameState` (all Firm/Office fields, `deck`, `deck_pos`, `pr_log`, `event_log`, `score`, `doj_rolls`, `seed`, `rng_state`; `cfg` excluded). So one hash covers every field, including final score.
- `rng_state` and `seed` can exceed `Int64.max` (e.g. 14727398570297873640 in `seed001_political`): they are unsigned 64-bit.
- Action JSON forms seen: `["chooseEvent","B"]`, `["borrow",12295]`, `["setRetainer",0,true]` (JSON bool), `["usePower",0,2]`, `["endFinance"]`. `usePower` for offices 1/2 may be 2-element (randplay) or carry `null`.
- **Golden coverage gaps** (grep over both sets): no `repay`, no `reinforce`, no Gouge stance, no Senate capture, no Quash (`usePower 1`), no Subsidy (`usePower 2`), and no rejected actions. Goldens alone cannot prove those paths.
- Bots probe options by reducing copies; the RNG lives in the state, so probes never advance it. Replaying the recorded actions therefore reproduces the run exactly.
- Python divides only in `arith.py` (`//` on absolute values) and `rng.py` (`%` on unsigned). No dict/set iteration in rules code; every tie-break is "strict comparison, lowest index wins" over list order.
- `spike/` is the throwaway Screen Time feasibility app for the other product (`PLAN.md` M1.0; XcodeGen, `GamefySpike*`). It does **not** constrain this package: no shared targets, no workspace. `PLAN.md` reserves `ios/` for that product; `Packages/` is free. The project path contains a space: quote every path.

## 2. Decisions made (with reasons)
| # | Decision | Reason |
|---|---|---|
| SD1 | **Replay, do not port bots.** Swift reads the recorded action list from each golden line and replays it. No `bots.py`/`randplay.py` port | Simplest; bots are deterministic policies whose output is already recorded. Porting ~700 lines of bot code adds a second parity surface that the app does not need |
| SD2 | API mirrors the reference: `reduce(_ state: GameState, _ action: Action) -> (GameState, [Event])`, RNG state inside `GameState` (`rngState: UInt64`); plus `newGame(seed:config:deck:)` and `replay(seed:actions:config:)`. The 3-argument spec §4 form is not built | Spec §4 allows the wrapper form; matching Python makes line-by-line review and debugging trivial |
| SD3 | All game quantities are Swift `Int` (64-bit on every supported target; a test asserts `Int.bitWidth == 64`; watchOS `arm64_32` is not a target). `seed` and `rngState` are `UInt64` | Avoids `Int64` casts everywhere while keeping D7's 64-bit range. Unsigned fields match the JSON values |
| SD4 | **Overflow: plain trapping operators** in all rules code. Wrapping `&+ &- &*` appear only in `SplitMix64.swift` | A trap is the Swift twin of the D7 `i64` assert: loud, never silent drift. Spec §5 bounds intermediates at about 2.7e16. Never build with `-Ounchecked` |
| SD5 | **Division:** `tdiv(a, b)` = precondition `b != 0`, then Swift `/` (which truncates toward zero, as the rule requires). `bp(x, r) = tdiv(x * r, 10000)`. `isqrt` = binary search as in `arith.py`. `/` and `%` appear only in `Arith.swift` and `SplitMix64.swift` (lint). No floor division exists in the engine; the only Python floor/ceil uses are on non-negative values (`isqrt`, `nearest_rank`) and are ported as explicit non-negative formulas | Python `//` floors, Swift `/` truncates: the classic drift (EP R1). Routing every division through one function keeps the U1 test meaningful |
| SD6 | **No floating point:** U19 runs as a real test (the spec regex `Double|Float|sqrt\(` over `Sources/`), plus an extended lint (SD7) with a self-test | Spec §4/§5 |
| SD7 | **Determinism lint** (same test file): Sources must not contain `import (UIKit|SwiftUI|AppKit)`, `Date(`, `UUID(`, `random`, `shuffled(`, `Set<`, `Dictionary<`, `hashValue`, `Decimal`, `NSNumber`; `import Foundation`/`CryptoKit` only in `StateHash.swift`; wrapping operators only in `SplitMix64.swift`; ` / `, `/=`, ` % `, `%=` (after stripping `//` comments) only in `Arith.swift`/`SplitMix64.swift`. Firms, offices, deck, `prLog` are arrays iterated by index; cards are a `switch` | Swift `Dictionary`/`Set` iteration order is randomised per process; Python's order is list order |
| SD8 | **Canonical JSON is hand-written** (no `JSONEncoder`): fixed key order equal to Python's sorted order (e.g. `deck` before `deck_pos`, `pi` < `pi_bar` < `pi_prev`, `V` before `action`), snake_case Python field names, decimal integers, `phase` raw strings `event, finance, actions, aiRivals, settlement, heatDoj, runOver`. `stateHash` = lowercase hex SHA-256 via CryptoKit | `JSONEncoder.sortedKeys` and number formatting are not specified to match Python byte for byte; a hand encoder is ~60 lines and testable against fixtures |
| SD9 | **Goldens are read in place**, not copied: tests locate the repo root from `#filePath` (`…/Packages/MVEEngine/Tests/MVEEngineTests/X.swift` → up 4) and read `tools/mve_ref/golden` and `golden_spec_v2`. Env `MVE_REPO_ROOT` overrides. Python-derived fixtures live in `Packages/MVEEngine/Fixtures/` (outside target dirs, so no SwiftPM resource rules) | One copy of the truth, no stale duplicate; regenerating goldens in Python is picked up automatically |
| SD10 | **What P8 compares:** for every line k of every file, Swift applies the line's action to the state from line k-1 (line 0 = `newGame(seed, preset)`), asserts no `.rejected`, then builds the row (action echoed verbatim from the parsed line, Swift `stateHash`, Swift key fields) with the canonical encoder and asserts **byte equality** with the golden line. At EOF the state must be `runOver`, the file must end with exactly one `\n`, and no lines remain. The first mismatch fails with file, line, action, both lines and the Swift canonical state | Byte equality of the full row checks the key fields and, through the hash, every state field after every action |
| SD11 | Golden rows are parsed with `JSONDecoder` into a row struct whose `action` is `[JSONScalar]` (`int`, `string`, `bool`, `null`; Bool tried before Int), then mapped to `Action`. The echo re-encodes the scalars, so `null` and 2-element forms round-trip | Keeps the input form exact without a custom parser |
| SD12 | `Event` is a Swift enum for log/UI; it is **not** parity-checked, except `.rejected(reason)` whose reason raw strings equal Python's (`wrongPhase`, `financeCapReached`, `noActionPoints`, `insufficientCash`, …) and are checked by the coverage set. Rejection order must mirror `engine.reduce` (`wrongPhase` → finance cap → AP → action-specific checks in Python order) | Python events are not in goldens; reason parity matters for the UI |
| SD13 | Python-derived fixtures come from a new script **`Packages/MVEEngine/Scripts/make_fixtures.py`** that imports `tools/mve_ref` via `sys.path` and writes to `Packages/MVEEngine/Fixtures/`. `tools/mve_ref/**` is not edited | Python reference stays frozen and its lint/tests untouched; the script is deterministic (rerun → identical bytes) |
| SD14 | Tests use **XCTest**, names carry spec IDs (`testU18_…`, `testP8_…`), so `swift test --filter U18` selects them | Stable `--filter` regex on `Target.Class/testName`; matches EP D8 |
| SD15 | Package: `swift-tools-version: 6.0`, one library target `MVEEngine` (no dependencies), one test target `MVEEngineTests`, platforms macOS 14 / iOS 17 (pending Q3). Swift 6 language mode; all model types are `Sendable` value types | Builds with the installed Swift 6.3.3; nothing needs newer APIs |

## 3. Layout
```
Packages/MVEEngine/
  Package.swift
  Sources/MVEEngine/  Arith.swift SplitMix64.swift Config.swift Formulas.swift State.swift
                      StateHash.swift Events.swift Settlement.swift Offices.swift Heat.swift Engine.swift
  Tests/MVEEngineTests/  TestPaths.swift LintTests.swift ArithRNGTests.swift StateConfigTests.swift
                      FormulaTests.swift SettlementTests.swift EventTests.swift OfficesHeatTests.swift
                      EngineTests.swift GoldenParityTests.swift CoverageParityTests.swift
  Scripts/make_fixtures.py
  Fixtures/  config_dump.json  canonical_states.jsonl  golden_stats.json  cov/*.jsonl
```
Shorthands used below: `PROJ="/Users/thaariq/Documents/gamefy app"`, `PKG="$PROJ/Packages/MVEEngine"`; `$ST` stands for `swift test --package-path "$PKG"`. "Passes" means exit 0 and the XCTest summary `Executed N tests, with 0 failures`. Every milestone also re-runs the full `swift test --package-path "$PKG"` (earlier tests stay green) and `cd "$PROJ" && python3 -m pytest tools/mve_ref/tests -q` (unchanged, all passed).

## 4. Milestones (sequential; S4 and S5 may run in parallel in worktrees, disjoint files)
Each is one `implementer` (Sonnet) slice; `runner` runs the commands; the main session reads the diff and output. Out of scope for **every** milestone: `tools/mve_ref/**` (read only), `docs/**`, `spike/**`, `ios/**`, `PLAN.md`, any UI, bots, save format.

### S0 Scaffold, lint, fixture script
- **In scope:** `Package.swift`, a placeholder `Sources/MVEEngine/Arith.swift` (empty namespace), `TestPaths.swift` (repo root from `#filePath`, `MVE_REPO_ROOT` override), `LintTests.swift` (U19 + SD7 + self-test on injected strings), `Scripts/make_fixtures.py`, generated `Fixtures/**`.
- **make_fixtures.py writes:** (1) `config_dump.json`: `{"DEFAULT": asdict(DEFAULT), "SPEC_V2": asdict(SPEC_V2)}` canonical. (2) `canonical_states.jsonl`: per preset × seeds {0, 1, 2, 7, 200, 2^63, 2^64-1}: `{"preset","seed","canonical","hash"}` of `new_game`, plus SPEC_V2 seed 1 with injected deck `[8,1,2,3,4,5,6,7,9,10,11,12]`. (3) `golden_stats.json`: per set (`golden`→DEFAULT, `golden_spec_v2`→SPEC_V2) per frozen bot, from `bots.run_game` seeds 1..200: `report.score_stats` fields, `bottom_decile_mean`, `surv_n`, `indicted_n`, `bankrupt_n`. (4) `cov/`: random-play games as in `test_properties.play_checked` (game/player seeds from `SplitMix64(20240607)` pairs, `RandomPlayer(pseed)`, step cap 1500), first 50 pairs × {DEFAULT, SPEC_V2}, file name `cov/<default|v2>_<NNN>_<gameSeed>.jsonl`; one row per **attempted** action = golden row + `"rejected": "<reason>"` or `""`. Option `--cov-games N` (default 50).
- **Acceptance:**
  - `swift build --package-path "$PKG"` exits 0. `$ST --filter Lint` passes (≥ 3 tests: U19 clean tree, SD7 clean tree, self-test flags `let x: Double`, `a / b`, `Set<Int>`, `random`).
  - `grep -rE "Double|Float|sqrt\(" "$PKG/Sources"` prints nothing (exit 1).
  - `$ST --filter testIntIs64Bit` passes; `$ST --filter testGoldenDirs` passes (finds exactly 600 `*.jsonl` in each of `golden/` and `golden_spec_v2/`).
  - `cd "$PROJ" && python3 Packages/MVEEngine/Scripts/make_fixtures.py && cp -R Packages/MVEEngine/Fixtures "$SCRATCH/f1" && python3 Packages/MVEEngine/Scripts/make_fixtures.py && diff -r "$SCRATCH/f1" Packages/MVEEngine/Fixtures` prints nothing (deterministic). `$SCRATCH` = the session scratchpad.
  - `ls "$PKG/Fixtures/cov" | wc -l` prints 100.

### S1 Arithmetic and RNG
- **In scope:** `Arith.swift` (`tdiv`, `bp`, `isqrt`, `clamp`), `SplitMix64.swift` (`next`, `bounded(_ n: UInt64)` with `t = (0 &- n) % n`, `shuffle12`), `ArithRNGTests.swift`.
- **Acceptance:** `$ST --filter "U1|U18"` passes, covering: U1 `tdiv(-1307500, 10000) == -130`; sign table `tdiv(7,2)=3, (-7,2)=-3, (7,-2)=-3, (-7,-2)=3`; `bp(-13075, 1000) == -1307`; `isqrt` 0,1,3,4,450 → 0,1,1,2,21; U18 seed 0 first output `0xE220A8397B1DCDAF`; first 1000 outputs for seeds 0, 1, 2^63 equal `tools/mve_ref/tests/fixtures/splitmix64_first1000.json` (hex strings, read in place); `bounded` threshold for 10000 is 1616; `shuffle12` for seed 1 leaves the RNG in the same state as 11 manual `bounded(i+1)` calls, i = 11 down to 1.

### S2 Config, state, canonical JSON, hash
- **In scope:** `Config.swift` (struct with every `config.py` field, `static let default`, `static let specV2` with `reinforceGain` 25 pinned explicitly, `func canonicalDump() -> String` in Python snake_case), `State.swift` (`Firm`, `Office`, `Phase`, `GameState`, `newGame` with A2 deck injection after the 11-draw shuffle), `StateHash.swift` (canonical JSON, `stateHash`), `StateConfigTests.swift`.
- **Acceptance:** `$ST --filter "StateConfig|U4"` passes: both config dumps byte-equal `Fixtures/config_dump.json`; every line of `canonical_states.jsonl` byte-equal in `canonical` and equal in `hash`; U4 on SPEC_V2: shares sum 10000, Pi [4000,3000,6000,6600], V [48000,36000,72000,79200], C1 equity 32000 (the D_max part of U4 needs `dMax` and is asserted in S4).

### S3 Pure formulas
- **In scope:** `Formulas.swift` (`monopolyExcess`, `lobbyDI`, `dojP`, `seatPrice`, `fund`, `prAmount`, `quashAmount`), `FormulaTests.swift`.
- **Acceptance:** `$ST --filter "U2|U3|U5|U6|U7|U9|U12"` passes with spec §9.1 values on SPEC_V2 (U2 10/0/0/30; U3 9,15,21 then 15; U5 13200/16800/20400/12000/11220; U6 26400/33600/24000; U7 25616; U9 0/200/3000/7800 and 1000/3000; U12 15,12,9,6,3,3) **and** the v2.1 table on DEFAULT (U2 15/0/0/46; U5 13215/16080/20400/11940/11232; U6 26431/32160/23880; U7 25647; U9 0/300/4500/10000 and 1500/4500).

### S4 Settlement and margin call
- **In scope:** `Settlement.swift` (`spillover`, `modifiers`, `updateShares`, `valuations`, `cashflow`, `interest`, `payRetainers`, `collateral`, `dMax` with the A13 override, `marginCallLoop` returning iterations, `settle` in §6.10 step-5 order), `SettlementTests.swift`.
- **Acceptance:** `$ST --filter "U4|U8|U13|U14|Settle"` passes: U4 D_max 16000 (SPEC_V2) and 19142 (DEFAULT); U8-settlement fixture → shares [2393,1901,2854,2852], raw [2523,1869,2803,2803], Pi [2928,2132,4657,5236], V [40272,29748,62328,69372], cash 6729, D_max 18382; U13 sales 8400/11200/11200, cash 800, debt 0, not bankrupt; U14 debt 9200, cash 0, bankrupt; iterations ≤ 25; spill cap -1200; residual tie to lowest index; margin clamp -3000/6500. Port fixtures from `tests/test_settlement.py`.

### S5 Event deck (parallel with S4)
- **In scope:** `Events.swift` (`options(state, card)`, `resolve(state, card, choice)`; costs, A12-A14, boosts/eventMods with timers, growth and LTV overrides), `EventTests.swift`.
- **Acceptance:** `$ST --filter Event` passes with ≥ 24 cases mirroring `tests/test_events.py`: every card × option, forced 7/11/12, unaffordable A → only B, card 8 B Influence floor 0, card 4 fee `bp(debt,500)` and 0 with no debt, card 11 with no independent firm, card 3 A Influence cap 100.

### S6 Offices, Heat/DOJ, scoring
- **In scope:** `Offices.swift` (capture, reinforce, setRetainer pre-arm, lobby, prSpin one per quarter, usePower audit/quash/subsidy with caps, counter-lobby, loyalty decay and loss, tenure), `Heat.swift` (Heat update, indictment before draw, DOJ draw with injectable `r`, divest + post-divest margin loop, A1 timer skips, `positionScore`, `lostRunScore = min(0, S)`, `finalScore`), `OfficesHeatTests.swift`.
- **Acceptance:** `$ST --filter "U10|U11|U12|U15|U16|OfficesHeat"` passes: U10 r 3999 hit (Heat -10, DivestLock 4) / r 4000 miss on SPEC_V2, and 5999/6000 on DEFAULT; U11 quash -15,-10,-5 then rejected, 3rd subsidy rejected; U12 PR 6 quarters -15,-12,-9,-6,-3,-3; U15 90 → 100 on both presets; U16 70 → 60; lost-run score: a fixture with S > 0 scores 0, with S < 0 scores S; indictment consumes no draw (`dojRolls` unchanged). Port fixtures from `tests/test_heat.py`, `tests/test_offices.py`.

### S7 Reducer and phase machine
- **In scope:** `Engine.swift` (`Action`, `Event`, `RejectReason`, `reduce`, phase gating, finance cap 16, AP, `buySeat` with seat-2 Heat 12/15/18 and C3 defense, `aiRivals`, auto phases 4-6 with bankruptcy short-cut, `replay`, `currentCard = deck[max(q,1)-1]`), `EngineTests.swift`.
- **Acceptance:** `$ST --filter "U5|U8|U17|Engine"` passes: U8-full via `reduce` with injected deck[0] = 8 and the §7 actions (from `tests/test_engine.py`) → U8 values, Inf 19, Heat 5, debt 5000, q 2, draws 12; U17 seat-3 purchase needs 15 Inf; illegal actions (seat 3 before 2, 3rd subsidy, buy under DivestLock, wrong phase, 17th finance action) return an identical `stateHash` and the Python reason string; every Int-argument action with `Int.max` and `Int.min` returns `.rejected` and does not trap; `newGame(1, .specV2)` replayed twice gives the same hash (P7 seed check).

### S8 Golden parity (P8) and Monte Carlo cross-check
- **In scope:** `GoldenParityTests.swift` (row parsing per SD11, row building per SD10, final-state collection).
- **Acceptance:** `$ST --filter P8` passes: all 600 `golden/` files on DEFAULT and all 600 `golden_spec_v2/` files on SPEC_V2 match byte for byte (one test per set; the failure message names the first bad file/line). `$ST --filter MonteCarlo` passes: per set and bot, Swift stats from replayed final states (`score`, `indicted`, `bankrupt`; mean = `tdiv(sum, n)`, lower median, nearest-rank P10/P90, max, bottom-decile mean, counts) equal `Fixtures/golden_stats.json` exactly. Whole suite runtime is recorded (target < 120 s in debug).

### S9 Coverage parity, rejections, properties
- **In scope:** `CoverageParityTests.swift`.
- **Acceptance:** `$ST --filter Coverage` passes: every `cov/` row matches byte for byte including `"rejected"` (rejected rows must leave the hash unchanged); a coverage assertion over all cov rows finds at least one **accepted** instance of each `Action` case, `setStance` with Gouge and Predatory, `usePower` 0/1/2, `captureOffice` 2, `repay`, `reinforce`, and at least one run each ending indicted, bankrupt and surviving, plus one divestiture (if any item is missing, raise `--cov-games` and regenerate; do not hand-write rows); P1-P5 invariants hold after every settlement along the cov replays; P7: replaying a prefix then the rest equals the full-replay hash.
- **DoD for the port:** full `swift test --package-path "$PKG"` passes, U19 grep clean, Python suite unchanged and green, then `/proj-review` (runner, then reviewer with spec §4-§6, §9.1-9.2, this file, the diff and the test summary).

## 5. Debugging a parity failure
Order the search the way the milestones are ordered: a P8/cov failure with S1-S7 green is almost always truncation order, tie-break, timer skip (A1) or rejection order. Get the Python full state at the failing line k (1-based, state after line k) and diff it against the Swift canonical state printed by the test:
`cd "$PROJ" && python3 -c "import sys,json; sys.path.insert(0,'tools/mve_ref'); from engine import replay; from state import canonical_json; from config import DEFAULT, SPEC_V2; L=[json.loads(x) for x in open(sys.argv[1])][:int(sys.argv[2])]; print(canonical_json(replay(int(sys.argv[3]), [x['action'] for x in L], cfg=SPEC_V2 if sys.argv[4]=='v2' else DEFAULT)[0]))" tools/mve_ref/golden/seed001_political.jsonl K 1 default`
(For `cov/` files take the game seed from the file name; rejected rows can stay in the action list, since they leave the state unchanged.)

## 6. Risks
| # | Risk | Mitigation |
|---|---|---|
| R1 | Truncation/order drift (e.g. a product split across two `bp` calls, `/` used directly) | SD5 + lint; S3/S4 pin hand values; byte-level P8 localises to one action |
| R2 | Golden coverage gaps (no repay, reinforce, Gouge, Senate, quash, subsidy, rejections) | S9 random-play set with a coverage assertion; unit tests in S5-S7 |
| R3 | `JSONDecoder` coerces `true`↔`1` or loses `UInt64` precision | SD11 Bool-first decoding; S8 asserts `setRetainer` decodes as Bool and `borrow` as Int; `rng_state` is never parsed for comparison (bytes are compared) |
| R4 | Swift traps where Python big-ints silently pass (unguarded sums) | Treat any trap as a parity bug; spec bound 2.7e16; S7 adversarial-argument test |
| R5 | Defaults change in Python (new tuning) without Swift | `config_dump.json` byte test fails; regenerate fixtures and goldens together, then update `Config.swift` in the same change |
| R6 | Repo-relative golden path breaks if the package moves, or tests run on an iOS simulator | `MVE_REPO_ROOT`; parity tests are macOS `swift test` only |
| R7 | CryptoKit is Apple-only | No Linux target (Q6); fallback `swift-crypto` or a pure-Swift SHA-256 behind the same function |
| R8 | Suite too slow in debug (≈1300 files, SHA per action) | Measure in S8; if > 120 s, run parity with `-c release` (overflow checks stay on) |
| R9 | No version control in the project folder: parity work without diffs or rollback | Q7 |
| R10 | Python bug discovered during the port | Swift mirrors Python (parity first); record the finding; rule changes go to the planner/PO and start in Python |

**Stop rule:** never edit goldens, fixtures by hand, expected values or `tools/mve_ref/**` to make Swift pass. Two failed attempts at the same mismatch → `debugger` (Opus) with the §5 state diff. If the debugger cannot close it, or it shows the reference itself is wrong, stop and ask the PO. Also stop if any milestone needs a file outside its scope.

## 7. Product-owner questions (recommendation first)
1. **Source of truth:** Python stays authoritative for rules and tuning; Swift follows via regenerated goldens. *Rec: yes, until the app ships; revisit then.*
2. **Port the bots?** *Rec: no* (SD1). Port later only if the app needs AI hints, an on-device Monte Carlo, or a "ghost" opponent; that would be its own plan with the role bots (`political_v3`, `aggressive_v5`), not the frozen trio.
3. **Minimum platform:** *Rec: iOS 17 / macOS 14* for the package (only CryptoKit and Swift 6 needed). The app target can raise it.
4. **Package vs Xcode project:** *Rec: SwiftPM package* (spec §4); the future app consumes it as a local package (XcodeGen, like `PLAN.md` D15).
5. **Add `Packages/MVEEngine/Scripts/make_fixtures.py` and ~10-15 MB of generated fixtures?** *Rec: yes* (SD13); alternative: put the coverage generator in `tools/mve_ref/` as a new file (touches the frozen tree).
6. **Linux support?** *Rec: no* (Apple-only, CryptoKit).
7. **Version control:** the folder has no git. *Rec: initialise git (or move Plutocracy into its own repo) before S0*, so every slice has a reviewable diff.
8. **Save format and P7 save/load (spec §4 `{version, seed, actions, snapshot}`):** *Rec: out of this port*; add with the UI plan. `GameState` stays `Codable`-ready but hashing never uses `JSONEncoder`.
