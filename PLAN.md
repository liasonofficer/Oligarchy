# PLAN.md: Plutocracy Mobile (placeholder title)

Turn-based, portrait, one-handed iPhone capital-and-control sim: 12 quarters, 4 firms, board seats, debt, political offices and an antitrust Heat meter (spec §1; plain-language summary in `docs/plutocracy-overview.md`).
**Status date: 2026-12-04.** This file is an index and status board only. The detailed plans live in `docs/` and win on detail; the rules live in `docs/plutocracy-mve-spec-v2.md` v2.2 ("spec §n") and win over everything. The old root PLAN.md belonged to another product (renamed, git-excluded, not part of this project).

## 1. Milestone board
| Milestone | Status | Evidence | Commit(s) |
|---|---|---|---|
| Python reference engine + Monte Carlo balance (`tools/mve_ref`) | DONE | M1-M6 all PASS on seeds 1-1000 and held-out 1001-2000 (r14-bd/r15-bd-heldout, reproduced by r16-defaults/r17-defaults-heldout); best-response BR02 **AMBER** (not RED), best exploit 108.7% of `political_v3` vs RED line 110% (spec §9.5; engine plan §21-§22) | `b439a03` (baseline: engine, reports, plans, spec) |
| Swift engine port S0-S9 + hardening (`Packages/MVEEngine`) | DONE | Byte-identical golden replay (600 `golden/` + 600 `golden_spec_v2/`), cov/covx parity, Monte Carlo stats parity; macOS and iOS 26.5 simulator (port plan §4; engine plan §23) | `73e283b` (S0-S1) ... `334e994` (S9), `cb0b0a9` (hardening) |
| Save format v1 + shell V0-V9 (`PlutocracyCore`, `apps/plutocracy`) + review fixes | DONE, review **PASS WITH NOTES** | V0, V8, V9 PASS (shell plan §9); V1-V4 checkpoint PASS-WITH-NOTES (shell plan §11); final review PASS WITH NOTES, open notes in §4 below | `a480932` (V1) ... `c42b313` (V7), `c221dd7` (V8), `adc19ee` (V9), `28aa9cf` (review fixes), `fff2ffe` (testPlayOneQuarter hardening) |
| Playtest CLI `tools/mve_ref/play.py` + facilitator sheet | DONE | `tools/mve_ref/PLAYTEST.md`; `--summary`, `--replay` | `d0bfc9c` |
| Human playtest | **NOT STARTED** | `tools/mve_ref/playtests/` does not exist yet (created on first run); no results recorded (overview §7) | - |
| Monetization | **DRAFT v1, no PO decisions** | `docs/plutocracy-monetization-plan.md` §9 questions unanswered, §10 pending; nothing implemented | `4db7c58` |
| Title / trademark | **OPEN** (launch blocker) | spec §11 Q1, §10 risk 7; monetization §9 Q6 | - |
| App Store readiness | NOT STARTED | Device-only checks, compliance (monetization M3), save-migration policy (shell plan Q3) all outstanding | - |
| Project overview doc | DONE | `docs/plutocracy-overview.md` | `c11e253` |

## 2. Next up (recommended order)
Recommendation (Opus): human playtest first with 5-8 testers; change balance only on playtest evidence; monetization after the playtest gates. Consistent with spec §10 risks 1 and 8 and monetization §7.

1. **Human playtest, 5-8 testers** (`tools/mve_ref/PLAYTEST.md`; CLI, not the app). Each tester plays run 1 without `--hint`.
   Accept: `/usr/local/bin/python3 tools/mve_ref/play.py --summary` lists >= 5 runs from distinct nicknames with `fun`, `clarity`, `again`, `minutes` filled; `play.py --replay tools/mve_ref/playtests/runs.jsonl --line N` prints `REPLAY OK` for every line; facilitator notes record per tester the quarter Heat was understood and hesitations; a short written readout judges monetization gates G1-G6 (monetization §7) and spec §11 Q5/Q7. Decide first whether `playtests/` is git-ignored or committed (PLAYTEST.md leaves it open).
2. **Balance changes, only if the playtest readout calls for one** (e.g. spec §11 Q7 option (b) or (c)). Python first, then Swift via regenerated goldens (port plan Q1).
   Accept: new tuning round in `TUNING_LOG.md`; M1-M6 pass on 1-1000 and 1001-2000; best-response re-run (`bestresponse/search.py ... --scale 1000`, engine plan §22) not RED, judged on absolute medians (spec §9.5 yardstick caveat); spec amended; `swift test --package-path Packages/MVEEngine` 0 failures; `rulesVersion`/`configDigest` change makes old saves load as incompatible (shell plan §3). If no change is needed, record "no balance change" with the reason.
3. **Monetization M0 (PO answers), then M1-M3** per monetization plan §5. Accept: as written there (M0: §10 filled, only that file changed; M1-M3: their listed `swift test` / `xcodebuild test` / `check_no_sdk.sh` commands).
4. **Shell review-notes cleanup** (§4 below). Not gating the playtest (playtest uses the CLI); can run in parallel as one Sonnet slice. Accept: each fixed note has a test (Core `swift test` or UI test) that fails before and passes after; full UI suite `Executed 7 tests, with 0 failures` (or the new count).
5. **Title + trademark, then App Store readiness** (device VoiceOver run, power-loss durability check, save-migration policy, privacy manifest, age rating). Accept: title chosen and search done (monetization §9 Q6 list); bundle id replaced; device checks written up in the shell plan §9.

## 3. Open PO decisions (all OPEN)
| # | Question | Recommended answer | Where |
|---|---|---|---|
| 1 | Is the Aggressive profile the intended fantasy? (Predatory line loses money: frozen `aggressive` median 14,057 vs 52,000 start) | (a) accept for the MVE, check in playtest; reopen with (b) only if testers find the monopoly line dull | spec §11 Q7 |
| 2 | Session length: "about 10 minutes, resumable" vs shorter runs | Keep 12 quarters; market "about 10 minutes" only if playtest gate G3 passes (shrinking voids the tuning) | spec §11 Q5; monetization §9 Q8 |
| 3 | Monetization §9 Q1-Q8: model, trial size, price, unlock scope, ads, title, age rating, session promise + Family Sharing | Q1 model B (3-run trial + one Full Game unlock), fallback A; Q2 3 runs started; Q3 USD 4.99 hypothesis, band 3.99-6.99; Q4 yes; Q5 no ads, drop "preview next card"; Q6 distinct title + searches; Q7 honest questionnaire, not Kids; Q8 yes/yes | monetization §9 |
| 4 | Title and trademark ("Plutocracy" collides with an existing PC game) | Pick a distinct title; search before reserving names/product ids | spec §11 Q1, §3; monetization §9 Q6 |
| 5 | Placeholders: display name `Plutocracy`, bundle id `com.example.plutocracy.mve` | Keep until title/trademark is done; no public build | shell plan §10 Q4 |
| 6 | Save migration across rule versions | None before launch (incompatible = archived); decide before the first public build | shell plan §10 Q3 |

## 4. Known open review notes (shell, after the final review; verified against code on 2026-12-04, not re-run)
Medium:
- **M4 UI test assertions weaker than V9 acceptance.** `testKillAfterAdvanceResumesPostAdvance` compares summary cash and lands on an event card but never asserts dashboard quarter = q+1; `testKeyNumbersReachableByLabel` checks Cash, Debt, Heat, Influence (and summary cash/heat/score) but not D_max, DOJ % or net worth S (shell plan §6 V9). OPEN.
- **M5 `chooseEvent` tap retry in the UI tests** (masks a possibly lost tap). The `testPlayOneQuarter` flake was not reproduced; that test was hardened in `fff2ffe` (longer waits, hittable check, diagnostics). The retry loop is still present. OPEN.
Low (all OPEN):
- `noRunState` error (run-over with no snapshot): Retry calls `dismissError()`, which returns early because the screen is not `.error`, so it does nothing.
- `GameController.lastRejection` is set but never shown by any app view.
- No Abandon in the UI: `abandon()` exists and is unit-tested but no view calls it; a run is only abandoned implicitly by New Run.
- Store directory falls back to the temp directory if Application Support is unavailable (`AppEnvironment.make`).
- 4 taps per quarter in the minimal path (event, end finance, advance, continue summary) vs spec §2's 3.
- UI tests are slow (about 13 min for the suite, as reported in the review; not re-measured).

## 5. Known caveats
- **Thin M2 margin:** Political median above Aggressive by only 3.7% (162,540 vs 156,765), 4.3% held-out (spec §9.5 caveat 3).
- **Yardstick circularity:** BR02 moved RED to AMBER because the Political reference changed (`political_v2` -> `political_v3`), not because the economy got harder; `aggressive_v5` is itself a search genome. Judge future best-response runs on absolute medians (spec §9.5).
- **Best exploit near the line:** 108.7% vs 110% RED-1; its P90 at 98.9% of the RED-3 line (spec §9.5 caveat 2).
- **Plaintext seed** in the save (Application Support): reveals deck and every DOJ roll; hygiene only; server-held seeds needed before any leaderboard or shared seed (spec §4; shell plan D6, A1).
- **Device-only checks unverified:** real VoiceOver, haptics, true power-loss durability of the atomic write, old-device performance (shell plan §7, §11).
- Balance verified only for scripted bots and one bounded search (spec §10 risk 1). Session length 8-15 min is an estimate (spec §2, §10 risk 8).

## 6. Test and verification commands (from the docs; run from the repo root unless noted)
```
python3 -m pytest tools/mve_ref/tests -q
swift test --package-path Packages/MVEEngine
swift test --package-path Packages/PlutocracyCore
bash Packages/MVEEngine/Scripts/check_access.sh
PROJ="/Users/thaariq/Documents/gamefy app"; cd "$PROJ/Packages/MVEEngine" && TEST_RUNNER_MVE_REPO_ROOT="$PROJ" xcodebuild test -scheme MVEEngine -destination 'platform=iOS Simulator,name=iPhone 17'
cd apps/plutocracy && xcodegen generate && git diff --exit-code -- Plutocracy.xcodeproj
xcodebuild -project apps/plutocracy/Plutocracy.xcodeproj -scheme Plutocracy -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO build
xcodebuild test -project apps/plutocracy/Plutocracy.xcodeproj -scheme Plutocracy -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
/usr/local/bin/python3 tools/mve_ref/play.py [--seed N | --hint | --summary | --replay FILE --line N]
```
Recorded counts (**not re-run for this file**): Python 411 passed; Swift engine 264 passed (debug) and check_access 8/8 at the V1-V4 checkpoint (shell plan §11); Core 49 test functions (overview §5, a `func test` count); UI `Executed 6 tests, with 0 failures` at V9 (shell plan §9), but the UI test file now defines 7 (`testAmountFieldEdgeCases` added later). `swift test` for PlutocracyCore is named in the plans only as a package; check on first use (overview §6).

## 7. Working rules
- Model routing, Opus budget, subagent roles and review flow: see `CLAUDE.md` (Claude-only routing). One `planner` pass and one `/proj-review` per milestone.
- Repo layout:
  - `docs/`: spec, plans, tuning opinions (index in overview §8).
  - `tools/mve_ref/`: Python reference engine, Monte Carlo, best response, `play.py`, goldens, reports, `TUNING_LOG.md`, `PLAYTEST.md`.
  - `Packages/MVEEngine/`: Swift engine, tests, fixtures, scripts.
  - `Packages/PlutocracyCore/`: UI-less controller, stores, presenters.
  - `apps/plutocracy/`: SwiftUI app (`project.yml`, committed `.xcodeproj`, `PlutocracyUITests`).
  - `spike/`, `docs/entitlement-request.md`: another product; not part of this game.
- Stop rules from the plans apply: never edit goldens, fixtures or `tools/mve_ref/**` to make Swift pass; rules change in Python first (port plan §6, shell plan §8).
- GitHub remote: `liasonofficer/Oligarchy` (SHA-256 object format). Local history was rewritten to exclude another product's files, so commit ids quoted in older docs may not exist in this history.

## 8. Questions for the main session (raised while writing this file)
- Q-A (resolved): commit ids on the board were checked against `git log --oneline` of this SHA-256 history; `0fa1a17` and `1c91a52` quoted in older docs/chat are pre-rewrite ids (now `cb0b0a9`/`73e283b`.. and `fff2ffe`).
- Q-B: Shell plan §9 logs only V0, V8, V9 (plus a stale "V0 pending" line) and does not record the final review verdict; V5-V7 results and the review should be logged there.
- Q-C: Several docs still say they are "not related to root PLAN.md" (other product); now stale.

## How to update this file
At each milestone boundary: update the board row (status, evidence doc section, commit id from `git log --oneline`), move items between §2-§4, and put detail in the relevant `docs/` plan, not here.
