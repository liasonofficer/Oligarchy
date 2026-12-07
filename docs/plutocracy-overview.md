# Plutocracy Mobile (placeholder title): Project Overview

Audience: someone new to the project (product owner, collaborator, playtester recruiter). Plain-language summary only. The rules are defined in `docs/plutocracy-mve-spec-v2.md` v2.2 ("spec §n"), which wins over this file if they disagree. "Plutocracy" and the bundle id `com.example.plutocracy.mve` are placeholders (title and trademark search are open, spec §11 Q1).

## 1. The pitch

A turn-based, portrait, one-handed iPhone **capital-and-control sim** (spec §1). You are a shadow owner running a holding company in one industry (Cloud and AI Infrastructure) with four firms. Over a fixed **12-quarter run** you buy seats on company boards, borrow against them, lobby for political offices and try to keep one meter, Antitrust **Heat**, from getting you indicted or broken up.

Each quarter you see an event card, make finance moves, spend 2 action points, and watch the market settle. A run ends after quarter 12, or sooner if you are indicted (Heat 100) or go bankrupt. Your **score** is your end net worth in $1k units (cash plus your share of firm value, minus debt, plus a bonus for office-quarters held, minus a small Heat penalty). You start at a net worth of 52,000 (about $52M). A lost run still scores, but never above 0 (spec §6.11).

Expected session length is 8-15 minutes for a first run and 5-8 for an experienced one. This is an estimate, not yet validated by playtest (spec §2).

## 2. Core loop and main mechanics

On screen, "Heat" is shown as **Antitrust Risk**; the spec and code keep the name Heat.

### A quarter (spec §2, §6.10)

| Phase | You | Notes |
|---|---|---|
| 1 Event | Choose option A or B on one of 12 event cards | Each card is drawn once per run, in a seed-shuffled order. Some parts are forced |
| 2 Finance | Set stances, toggle retainers, borrow, repay | Costs no action points. Max 16 finance actions per quarter |
| 3 Actions | Spend 2 action points (AP) | Lobby, buy a seat, capture an office, reinforce, use an office power, PR spin |
| 4 AI rivals | Automatic | Independent firms pick stances; firm C4 can counter-lobby |
| 5 Settlement | Automatic | Market shares, profits, valuations, cash flow, interest, retainers, margin calls |
| 6 Heat and DOJ | Automatic | Heat update, loyalty decay, indictment check, DOJ roll |

### Resources and mechanics

| Term | In plain words | What it is for |
|---|---|---|
| Cash, debt | Money in $1k units; you start with 20,000 cash, 0 debt | Pays for seats, lobbying, retainers and interest |
| Credit limit (D_max) | A share of your collateral (your seat-weighted firm values); 5982 bp in v2.2 | Caps borrowing. If debt exceeds it, a margin call sweeps cash, then force-sells seats at 70% (spec §6.6) |
| Firms and seats | 4 firms, 3 board seats each. You must buy seats in order 1, 2, 3 | 2 seats means **Control**. Controlled firms pay you seats/3 of profit; losses are charged to you |
| Control and synergy | Controlling several firms adds margin to each, plus a conglomerate bonus from the third | Rewards a monopoly, which Heat then works against (spec §6.4) |
| Stances | Standard, Predatory, Gouge per controlled firm | Trade market share, margin and Heat. Predatory and Gouge add Heat each quarter (spec §6.3) |
| Influence | A currency you build by lobbying (spend cash, gain Influence, cap 100) | Needed to capture offices and for seat 3 |
| Offices | Industry Regulator, Attorney General, Senate Chair | Capture with Influence. Regulator cools Heat; AG softens DOJ risk and can quash probes; Senate Chair boosts margins and can give a cash subsidy (spec §6.7) |
| Loyalty, retainers | Each office has Loyalty that decays each quarter. A paid retainer stops the decay; Reinforce is an emergency top-up | Below 50 Loyalty the office is lost |
| Heat | Antitrust attention, from taking control, owning large market share, aggressive stances and some events | At 50+ you get "Scrutiny" (dearer interest and seats, weaker lobbying). From 61 (71 with AG) the DOJ may roll each quarter. At 100 you are indicted (run lost) |
| DOJ probe (divestiture) | A seeded roll each quarter; a hit forces a seat sale, gives -10 Heat and locks that firm for 4 quarters | The brake on monopoly play (spec §6.8) |
| Audits | Regulator power: adds Heat, hurts an independent firm's margin and makes its seats cheaper | A political lever (spec §6.7) |
| PR and Media Spin | Costs 8,000, lowers Heat, with diminishing returns | Heat management |

## 3. How a run ends and how it is scored

- **Survived:** you finish quarter 12. Score `S = cash + sum(firm value x seats / 3) - debt + 2,000 x office-quarters held - 200 x Heat` (spec §6.11).
- **Lost run:** indictment (Heat 100, checked in the Heat phase) or bankruptcy (margin loop cannot cover cash or debt). Score is `min(0, S)` at the moment of loss.
- **Yardsticks:** three scripted reference bots, median final score over seeds 1-1000, in $1k (spec §9.5):

| Yardstick | Bot | Median | What it represents |
|---|---|---:|---|
| Conservative | `conservative` | 95,027 | Never borrows, minority seats only. A safe, low-ceiling floor (survival 100%) |
| Political | `political_v3` | 162,540 | Captures offices, takes control of one more firm. Best median and survival (100%) |
| Aggressive | `aggressive_v5` | 156,765 | Borrows, buys firms, Gouges late. Highest ceiling (P90 192,787) but about 2.8% lost runs |

The in-game run-over screen and the playtest CLI show these as comparisons. They are scripted bots, not targets for humans (PLAYTEST.md).

## 4. Design principles

- **Integer-only, deterministic engine.** Money in $1k `Int64`, rates in basis points, truncation toward zero, integer square root, no `Double`/`Float` in rules code (enforced by a lint test). Spec §4-§5.
- **Seeded runs.** A run is fully determined by its seed and the list of actions. The SplitMix64 RNG is called a fixed number of times: 11 for the deck shuffle plus one DOJ roll per quarter, even when the probability is 0 (23 draws per full run). No other randomness exists; the rival AI is deterministic.
- **One pure `reduce` function.** The UI only renders state and sends actions; illegal actions are rejected with a reason and change nothing (spec §4).
- **Anti-scum, commit-before-publish saves.** A save is the seed plus the accepted action log plus a final hash, replayed through the engine on load. Every accepted action is durably written before its result reaches the screen, so killing the app cannot undo a DOJ roll. No fallback to an older file. Spec §4; `docs/plutocracy-save-and-shell-plan.md`.
- **Visible numbers.** Modifiers are additive and shown as tags (spec §1). Refused actions are greyed with a reason and cost nothing.

## 5. What exists today

| Component | Status |
|---|---|
| Python reference engine and Monte Carlo harness, `tools/mve_ref` | Complete. Rules v2.2, scripted bots, golden files, balance reports, best-response search |
| Balance targets M1-M6 | All pass on seeds 1-1000 and held-out seeds 1001-2000 (spec §9.5, reports `r14-bd`, `r15-bd-heldout`) |
| Best-response check BR02 | **AMBER**, not RED: best exploit found has median 108.7% of `political_v3` (RED line is 110%) |
| Swift engine, `Packages/MVEEngine` | Complete, byte-identical to Python on golden replay (60,276 lines) and Monte Carlo stats parity; also adds `GameSession`, legal-actions API and save codec |
| `Packages/PlutocracyCore` | UI-less layer: game controller, file save store with quarantine of corrupt files, run history, presenters (display models) |
| SwiftUI app, `apps/plutocracy` | Built (milestones V7-V9). Screens: Start, Dashboard, Event, Finance, Actions (with amount sheet), Quarter Summary, Run Over (with yardsticks), History, How to Play, Error |
| Save format v1 | Text file, one JSON array per line: header then one action per line (spec §4) |
| Playtest CLI, `tools/mve_ref/play.py` | Text front end over the real reference engine, with a facilitator sheet |

**Test counts as last recorded** (shell plan §11 for the Swift engine and Python; the Core and UI counts are from the V9 results and a count of `func test` in the repo):
264 engine tests (debug), 411 Python tests, 49 Core test functions, 6 UI tests (shell plan §9, V9). Note: the UI test file now defines 7 test functions, so the recorded 6 may be one behind. These counts have not been re-run for this document.

### Repo map

| Path | What it is |
|---|---|
| `docs/` | Spec, plans, tuning opinions (indexed in section 8) |
| `tools/mve_ref/` | Python reference engine (`engine.py`, `config.py`, `bots.py`, ...), `montecarlo.py`, `report.py`, `play.py`, `tests/` |
| `tools/mve_ref/golden/`, `golden_spec_v2/` | Golden action/hash files that the Swift engine replays |
| `tools/mve_ref/reports/` | Monte Carlo and best-response reports (r00 to r17, br01, br02) |
| `tools/mve_ref/TUNING_LOG.md` | Log of every tuning round |
| `tools/mve_ref/PLAYTEST.md` | Playtest facilitator sheet |
| `tools/mve_ref/playtests/` | Playtest results, created on first run, git-ignored |
| `Packages/MVEEngine/` | Swift engine package and its tests, fixtures and scripts |
| `Packages/PlutocracyCore/` | Swift UI-less layer (controller, stores, presenters) |
| `apps/plutocracy/` | SwiftUI app (`project.yml` for XcodeGen, `Plutocracy.xcodeproj`, `PlutocracyUITests`) |

## 6. How to run and try it

Playtest in a terminal (from `tools/mve_ref/PLAYTEST.md`; run from the repo root):

```
/usr/local/bin/python3 tools/mve_ref/play.py                 # new random seed per tester
/usr/local/bin/python3 tools/mve_ref/play.py --seed 7        # fixed seed
/usr/local/bin/python3 tools/mve_ref/play.py --hint          # shows what political_v3 would do
/usr/local/bin/python3 tools/mve_ref/play.py --summary       # table of logged playtest runs
```

Run the test suites (from the plans):

```
python3 -m pytest tools/mve_ref/tests -q
swift test --package-path Packages/MVEEngine
swift test --package-path Packages/PlutocracyCore
```

Build the app (XcodeGen is required; `project.yml` defines the `Plutocracy` scheme; the iPhone 17 simulator is the device the plans used):

```
cd apps/plutocracy && xcodegen generate
xcodebuild -project Plutocracy.xcodeproj -scheme Plutocracy \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO build
```

UI tests use `xcodebuild test` with the same project, scheme and destination (shell plan V8/V9). The `swift test` line for `PlutocracyCore` is the obvious analogue of the engine command; the plans name it only as a package, so check it on first use.

## 7. Status and what is not decided

**Playtest has not started.** The facilitator sheet and CLI exist, but no human results are recorded. Balance is verified only against scripted bots and one bounded search (spec §9.5, §10 risk 1). A human playtest is the recommended next check.

Open product-owner questions:
- **Aggressive fantasy** (spec §11 Q7): the "Predatory monopolist" line loses money (frozen `aggressive` bot median 14,057 vs a 52,000 start), while the late-Gouge line scores well. The spec recommends accepting this for the MVE and checking it in playtest.
- **Session length** (spec §11 Q5): is "about 10 minutes, resumable" acceptable, or must runs shrink? Shrinking would void the tuning.
- **Monetization** (spec §11 Q4, Q6; draft in `docs/plutocracy-monetization-plan.md`): the draft recommends a free 3-run trial plus one paid unlock, with prices marked as hypotheses. No PO decision yet, nothing implemented.
- **Title and trademark** (spec §11 Q1, §3): "Plutocracy" collides with an existing PC game; a launch blocker for any public build.
- Placeholders: display name `Plutocracy`, bundle id `com.example.plutocracy.mve`.
- Reversion target (spec §11 Q3) is treated as decided unless reopened.

Known caveats:
- **Thin M2 margin:** Political median beats Aggressive by only 3.7% (162,540 vs 156,765).
- **Yardstick circularity:** `aggressive_v5` came from the best-response search, and BR02's move from RED to AMBER came from changing the Political reference, not from a harder economy (spec §9.5).
- **Best exploit close to the line:** 108.7% of Political against a 110% RED threshold.
- **Seed in plaintext** in the save file (Application Support). Hygiene only; must be replaced by server-held seeds before any leaderboard or shared seed (spec §4).
- **Device-only checks unverified:** real VoiceOver, and power-loss durability of saves, are not tested; simulator checks only (shell plan §8, §11).
- Everything marked as a price, trial size or conversion in the monetization plan is a hypothesis.

## 8. Document index (`docs/`)

| File | One line |
|---|---|
| `plutocracy-mve-spec-v2.md` | Game rules, engine contract, balance targets and status (v2.2); the source of truth |
| `plutocracy-engine-plan.md` | Python engine and Monte Carlo build plan, with the PO decisions 1-17 that set the tuned values |
| `plutocracy-tuning-diagnosis.md` | Diagnosis of the first (r00) baseline run |
| `plutocracy-tuning-opinion.md` | Opus opinion after the first knob search |
| `plutocracy-tuning-opinion-2.md` | Opinion on the Aggressive ceiling under the v2 constraints |
| `plutocracy-tuning-opinion-3.md` | Opinion on why the Aggressive ceiling was unreachable |
| `plutocracy-best-response-plan.md` | Plan for the exploit-search (best-response) check |
| `plutocracy-br01-fix-plan.md` | Fix plan after the first best-response result (BR01, RED) |
| `plutocracy-swift-port-plan.md` | Plan for the Swift engine port and its parity tests |
| `plutocracy-save-and-shell-plan.md` | Save format, `GameSession`, `PlutocracyCore` and the SwiftUI app, with results log |
| `plutocracy-monetization-plan.md` | Draft monetization design; no PO decisions yet |
| `entitlement-request.md` | Draft Apple Family Controls entitlement request for a different app (screen-time tool); unrelated to this game |
| `plutocracy-overview.md` | This file |
