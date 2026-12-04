# Plutocracy Mobile (placeholder title): Monetization Design (plan)

Status: DRAFT v1 (planner, Opus, 2026-12-04). Nothing implemented. Nothing here is a PO decision until the PO answers section 9.
Inputs: `docs/plutocracy-mve-spec-v2.md` v2.2 ("spec §n", especially §1-§4, §9.5, §10, §11 Q1/Q4-Q7), `docs/plutocracy-engine-plan.md`, `docs/plutocracy-save-and-shell-plan.md` ("shell plan", V0-V9 built), `tools/mve_ref/PLAYTEST.md`.
Not related to root `PLAN.md`, `spike/` or `ios/` (other product).
Shorthands as in the shell plan: `PROJ="/Users/thaariq/Documents/gamefy app"`, `PKG="$PROJ/Packages/MVEEngine"`, `CORE="$PROJ/Packages/PlutocracyCore"`, `APP="$PROJ/apps/plutocracy"`, `DEST='platform=iOS Simulator,name=iPhone 17'`.

**Data honesty.** This document has no market data: no conversion rates, price elasticity, retention or revenue figures. Every price and every free-tier size below is a **hypothesis (H)** to validate. The only evidence available later is 5-8 playtesters (qualitative, too few for rates), then App Store Connect's own App Analytics after release (Apple-aggregated, no SDK).

## 1. Goal and constraints
Goal: choose a way to charge for the game that is simple enough for a solo developer, works fully offline, and cannot weaken the integer-deterministic engine, the replay-validated save (format v1) or the commit-before-publish anti-scum design.

Facts that constrain the design (from the inputs):
- Offline single-player iOS (SwiftUI, iOS 17, iPhone, portrait). No accounts, no server, no analytics, no networking (shell plan non-goals).
- One run = 12 quarters, at least 3 taps per quarter; spec §2 estimates 8-15 min for a first run and 5-8 min experienced (unvalidated). Session length is still open (spec §11 Q5).
- **Content at launch = one scenario**: 1 industry, 4 firms, 3 offices, one fixed 12-card deck. Every run uses the same cards in a seed-shuffled order; replay value comes from the shuffle, the DOJ rolls and strategy (Conservative / Political / Aggressive yardsticks: medians 95027 / 162540 / 156765 k).
- Engine: pure, integer-only, `reduce` is the only mutation path; `ConfigPreset` (`default`, `specV2` for tests) with a SHA-256 `configDigest` in the save header; save = seed + preset + action log + final hash.
- Seed is stored in plaintext in Application Support; secrecy is hygiene only (spec §4, shell plan D6/A1). Any leaderboard or shared seed needs server-held seeds first.
- The Aggressive "Predatory monopolist" fantasy currently loses money (frozen `aggressive` median 14057 vs a 52000 start; spec §11 Q7, rec (a) accept). A player who buys the game for that fantasy may feel misled.
- Title "Plutocracy" collides with an existing PC game (spec §3.4, §10.7): a launch blocker.

## 2. Candidate models (judged against this game)
Scale: + good fit, 0 neutral, - poor fit. "Eng" = engineering cost for a solo developer.

### A. Premium, one price up front
Free: nothing. Paid: the whole game.
- + Zero StoreKit code: no entitlement, restore, paywall or gating. Nothing can touch the engine.
- + Best privacy story (no data, no ads), no gambling-adjacent optics, simplest App Review.
- - A player cannot try a rules-heavy economic sim before paying; spec §2 says the first run takes up to 15 min to understand. Refund requests go through Apple, not the developer.
- - With one scenario and one deck, buyers may judge content as thin after a few runs (H: unknown until playtest shows how many runs people want).
- 0 Discoverability of paid apps versus free apps: commonly believed to be worse; **no data here**, treat as H.
- Determinism/anti-scum: unaffected.

### B. Free download, free trial of N runs, one non-consumable "Full Game" unlock (RECOMMENDED, section 3)
Free: N complete runs of the base scenario (H: N = 3). Paid once: unlimited runs plus every quality-of-life feature and every scenario shipped in version 1.x.
- + Lets a player learn the rules and see whether the Political/Aggressive lines click before paying; matches spec §3.1 ("one paid unlock") in spirit.
- + One non-consumable product, StoreKit 2 only, works offline after purchase; no server.
- + Gate lives only in the shell at "New Run"; the engine, save format and digest are untouched.
- - Needs StoreKit 2, restore, a paywall and tests (about 3 small milestones, section 5).
- - Trial counter is local; deleting the app resets it. Accepted: there is no competitive stake and Keychain/iCloud persistence adds failure modes.
- - App Review: a "free trial" via non-consumable must say clearly what is free and what is paid before purchase (App Store Review Guideline 3.1.1 as understood here; re-read the current guideline before submission).

### C. Free core, paid scenario/expansion packs (non-consumables)
Free: the base scenario, unlimited. Paid: extra industries/decks/eras (spec §11 Q4 recommendation: "Modern era fully free, one unlock for future eras").
- + Most generous to players; fits the "eras" vision; each pack is a new `ConfigPreset` with its own digest, which the save header already carries.
- - **There is nothing to sell at launch.** Revenue waits for a second scenario.
- - Each pack is a game-design and balance project, not content entry: the event deck and card effects are rules code (spec §6.9), so a new deck needs engine work, new goldens, a Monte Carlo cycle and a best-response check per pack (spec §9.5 shows how thin current margins are: BR02 AMBER at 108.7% of Political). Large cost per pack for a solo developer.
- 0 Fine for determinism if each pack is a separate preset and paid packs never alter the free preset.

### D. Free with ads (interstitial and/or rewarded) and/or consumables
- - Ad SDKs need networking, tracking-consent (ATT) handling, a privacy label with data collection and third-party code in an app whose design has none of this; breaks "no networking, no telemetry".
- - Rewarded ads in spec §3.1 ("preview the next event card") **leak the deck**: they give paid/ad-funded foreknowledge and contradict the seed-secrecy rule A1 (views get presenter models only, never future cards). Recommend dropping that reward regardless of model.
- - Any consumable that changes a run (extra AP, cash, Heat relief, undo, "continue after indictment", re-roll of a DOJ draw or the seed) is pay-to-scum: it defeats commit-before-publish and makes scores incomparable with the bot yardsticks. Excluded outright (spec §3.2 already removed the Legal Bailout).
- - Randomised paid rewards are loot-box style; excluded. A paid "re-roll seed" is also a randomised purchase.
- - Corruption/bribery/DOJ-risk theme plus ads and consumables reads as gambling-adjacent; raises age-rating and review risk.
- Only defensible variant: purely cosmetic ads-free supporter tip. Not worth the SDK.

### Summary
| Criterion | A Premium | B Trial + unlock | C Packs | D Ads/consumables |
|---|---|---|---|---|
| Short session, try-before-buy | - | + | + | + |
| Replay value with one deck | 0 | + (unlock = unlimited) | - (nothing to buy) | 0 |
| No server / offline | + | + | + | - |
| Determinism and anti-scum | + | + | + | - (consumables) |
| No loot-box randomness | + | + | + | - (re-rolls) |
| Privacy / kids / gambling optics | + | + | + | - |
| Solo-dev engineering | + | 0 | - (per-pack tuning) | - |
| Revenue at launch | + | + | - | 0 |

## 3. Recommendation (model B)
**Free download; the first N = 3 runs (H) of the base scenario are free; one non-consumable "Full Game" unlock (H: USD 4.99 tier, test band 3.99-6.99) gives unlimited runs, seed replay and every scenario released in 1.x. No ads, no consumables, no subscription.**

Reasons:
1. The game is short but rules-heavy; a trial of whole runs lets players reach "I understand Heat" (PLAYTEST.md records the quarter this happens) before paying.
2. It is the only model that earns at launch with one scenario and stays offline, server-free and engine-neutral.
3. One product keeps StoreKit, restore and App Review simple; Model C remains possible later as additional non-consumables without changing B.
4. Fallback is cheap: if playtest says people do not replay (section 7, G2), switch to A by removing the gate (one flag).

Free vs paid:
| Feature | Free (trial) | Full Game |
|---|---|---|
| Base scenario runs | 3 runs started (H) | unlimited |
| Resume an in-progress run | always | always |
| Run history, bot yardsticks on run-over screen | yes | yes |
| How to play | yes | yes |
| Replay a finished run's seed / enter a seed (section 5, M4) | no | yes (optional milestone) |
| Future scenarios in 1.x | locked (visible, marked paid) | yes |
| Hints (bot suggestions) | not sold in any tier (would contaminate the yardstick comparison) | - |

Price points are **unvalidated hypotheses**: USD 4.99 as the default, 3.99 and 6.99 as the test band. Rationale is only "a one-time unlock for a short-session indie strategy game"; no comparable data was gathered. Validate by PO judgement plus the playtest "would you pay" question (section 7), then post-launch App Analytics; Apple allows price changes without a new build.

Policy decisions in this plan (PO may override):
| # | Decision | Reason |
|---|---|---|
| P1 | Entitlement is **never an engine input**: `GameSession(seed:preset:)` is identical with and without purchase | Keeps every run comparable with yardsticks and goldens; no digest change |
| P2 | Gate only at **New Run** (start screen). Never mid-run, never on resume, never on run-over before the score is shown | A paywall mid-run could interrupt a commit; resuming must stay exact (shell plan §4) |
| P3 | **Trial counts runs started** (header written), derived from local history + current save; no new persisted counter | Counting finished runs lets abandon farm free runs; deriving avoids a second source of truth |
| P4 | StoreKit 2 `Transaction.currentEntitlements` is the source of truth at launch; in-memory cache only; no own entitlement file | No file to corrupt or forge; StoreKit verifies the signed transaction on device |
| P5 | Refund/revocation: blocks **new** runs; an in-progress run can be finished | Losing a run in progress punishes the player for an Apple-side event |
| P6 | Family Sharing **on** for the non-consumable (PO may override) | Common for one-time unlocks; no engineering cost |
| P7 | Drop the spec §3.1 rewarded ad "preview next event card" | Leaks future cards; contradicts A1 |
| P8 | Leaderboards, weekly/daily seeds, Game Center, subscription: deferred and not monetized | Plaintext seed means foreknowledge; needs server seeds first (section 6) |

## 4. Fairness, policy and privacy checks (apply to every milestone)
- No purchase can: change `Config`, add AP/cash/Influence, lower Heat, undo or re-roll anything, reveal the deck, or continue a lost run.
- No randomised purchase. No ad, analytics or attribution SDK. No `URLSession`/`Network` use in `PlutocracyCore` (StoreKit's own traffic is Apple's).
- Privacy manifest (`PrivacyInfo.xcprivacy`) declares no tracking and no collected data; App Store privacy label "Data Not Collected" (to confirm against the final binary).
- Not in the Kids Category (theme: bribery, hush money, political corruption). The DOJ roll is a game mechanic, not wagering: no real money or prize value enters or leaves a run. Age rating is answered from Apple's questionnaire (section 9 Q7).
- Restore Purchases button is required for a non-consumable; it lives on the paywall and in a small settings/about sheet.

## 5. Shell/engine changes as milestones (M0..M5)
Out of scope for **every** milestone: `$PKG/Sources/**` rule files and `Save.swift` behaviour (M0-M4 need **zero** engine changes), `tools/mve_ref/**`, goldens and fixtures, the spec, root `PLAN.md`, `spike/`, `ios/`. Every milestone re-runs `swift test --package-path "$PKG"` (0 failures, count unchanged), `swift test --package-path "$CORE"` (0 failures), and the existing UI tests `xcodebuild test -project "$APP/Plutocracy.xcodeproj" -scheme Plutocracy -destination "$DEST" CODE_SIGNING_ALLOWED=NO` (all earlier tests still pass). Same stop rule as the shell plan.

**M0 PO decisions and store setup (manual, no code).** In: this file's section 9 answers recorded here; App Store Connect: Paid Applications agreement, tax/banking, bundle id (after title, Q6), one non-consumable product id (proposed `<bundle>.fullgame`), price tier, Family Sharing flag. Out: all code. Accept: section 10 lists the PO answers; product id and price written in section 10; `git diff --stat` shows only this file. Blocks M2 (needs the product id); M1 can start before.

**M1 PlutocracyCore entitlement model and gate (UI-less).** In: new `$CORE/Sources/PlutocracyCore/Entitlements.swift` (`protocol EntitlementProvider { var isUnlocked: Bool { get async }; var updates: AsyncStream<Bool> }`, `MemoryEntitlementProvider`), new `ContentCatalog.swift` (static table preset -> `Access.free | .trial | .paid(productID)`; launch table: `default` = trial, `specV2` = DEBUG only), `TrialPolicy` (`freeRuns = 3`, `runsStarted(history:hasSave:)`), `GameController` gains `startAvailability` (`.allowed`, `.trialRemaining(n)`, `.paywall`) and `newRun()` refuses when `.paywall` (screen `.paywall`, no save written); tests `EntitlementTests.swift`. Out: StoreKit, app views, engine. Accept: `swift test --package-path "$CORE" --filter Entitlement` passes with: (a) locked + 0/1/2 runs in history -> `.trialRemaining(3/2/1)`, 3 -> `.paywall`, abandoned and lost runs count; (b) a current save counts as started and **always resumes** when locked (P2, P5); (c) locked at limit: `newRun()` writes nothing (spy store has no commit) and screen is `.paywall`; (d) unlocked: unlimited, no trial text; (e) revocation mid-run (provider flips to false) leaves screen, hash and save unchanged; the next `newRun()` shows paywall; (f) **engine neutrality**: for seeds 1..50 the first-commit save text is byte-identical with provider locked-in-trial vs unlocked; (g) lint test: `$CORE/Sources` has no `import StoreKit`, `URLSession`, `import Network`, `Double`, `Float`. Full core suite 0 failures.

**M2 StoreKit 2 integration, paywall, restore (app).** In: `$APP/Plutocracy/Store/StoreKitEntitlementProvider.swift` (`Product.products(for:)`, `product.purchase()`, verify `VerificationResult`, `Transaction.currentEntitlements`, a `Transaction.updates` listener started at app launch, `transaction.finish()`, `AppStore.sync()` for restore), `$APP/Plutocracy/Store/Plutocracy.storekit` (local StoreKit configuration with the M0 product), `PaywallView`, start-screen trial line ("2 free runs left"), Restore button on paywall and About sheet, `project.yml` (scheme run option `storeKitConfiguration`, new hosted unit-test target `PlutocracyStoreTests`), DEBUG launch arg `-uiTestEntitlement locked|unlocked` and `-uiTestRunsStarted N` (ignored in Release, like D12). Out: engine, Core logic beyond wiring. Accept:
- `cd "$APP" && xcodegen generate && git diff --exit-code -- Plutocracy.xcodeproj` exits 0 after the committed regenerate.
- `xcodebuild test -project "$APP/Plutocracy.xcodeproj" -scheme Plutocracy -destination "$DEST" -only-testing:PlutocracyStoreTests CODE_SIGNING_ALLOWED=NO` -> `0 failures`, using `SKTestSession(configurationFileNamed: "Plutocracy")`: purchase succeeds -> `isUnlocked == true`; `clearTransactions()` -> false; refund via `refundTransaction` -> false and `updates` emits false; `askToBuyEnabled` pending purchase -> still locked; failed purchase (`failTransactionsEnabled`) -> locked and an error is shown, not a crash; restore (`AppStore.sync` path) after reinstall simulation -> true.
- UI tests pass: `testTrialCountdownShown` (`-uiTestEntitlement locked -uiTestRunsStarted 1`: start screen says 2 free runs left), `testPaywallAtLimit` (`-uiTestRunsStarted 3`: New Run shows paywall with price text, "Restore Purchases" button, and the free/paid list), `testResumeNeverPaywalled` (start a run, `terminate`, relaunch with `-uiTestEntitlement locked -uiTestRunsStarted 99`: resumes to the dashboard), `testUnlockedNoTrialText`.
- Manual (documented, not automatable here): purchase and restore on a device with a Sandbox account; airplane mode after purchase -> still unlocked on relaunch (verifies P4 offline assumption, risk K3).

**M3 Compliance pass (app metadata, no gameplay).** In: `$APP/Plutocracy/PrivacyInfo.xcprivacy` (NSPrivacyTracking false, no collected data types; required-reason APIs declared only if used, e.g. file timestamps), About sheet text (what is free, what Full Game includes, restore, no ads, no data collected), a source lint script `$APP/Scripts/check_no_sdk.sh`. Out: code paths. Accept: `bash "$APP/Scripts/check_no_sdk.sh"` exits 0, asserting no `GoogleMobileAds|AppTrackingTransparency|ASIdentifierManager|URLSession|import Network|Firebase|Analytics` in `$APP/Plutocracy`, `$CORE/Sources`, `$PKG/Sources`, and that `project.yml` lists no remote package; `plutil -lint "$APP/Plutocracy/PrivacyInfo.xcprivacy"` OK; the Release build `xcodebuild -project "$APP/Plutocracy.xcodeproj" -scheme Plutocracy -configuration Release -destination "$DEST" CODE_SIGNING_ALLOWED=NO build` succeeds and `strings` on the built binary contains no `-uiTestEntitlement` handling path (or a unit test proves the args are ignored in Release, as D12). Then `/proj-review` of M1-M3.

**M4 (optional, after G2) Seed replay as a paid perk.** In: `RunRecord` gains optional `seed: String?` (decimal, written only at run end; Codable default nil so old history loads), history row "Play this seed again" (paid), DEBUG-free seed entry field (digits only, `UInt64`, same validation as save header `seed`), tests. Out: engine, save format (the save header already stores the seed). Accept: `swift test --package-path "$CORE" --filter SeedReplay`: an old history file without `seed` decodes; a finished run's record holds its seed; replay start writes a header with that seed and `preset` default; **an in-progress run's seed is never exposed** by any presenter (test over all presenter models of 20 mid-run states: no field equals the seed string); seed input rejects `"+5"`, `"05"`, `"18446744073709551616"`, empty; locked users get `.paywall`. UI test `testReplaySeedPaid`. Note: a replayed seed has known cards and DOJ rolls by design; its score is still recorded but flagged `replayedSeed: true` in history.

**M5 (deferred, design only) Scenario packs.** Not scheduled. Preconditions: (1) event deck and card effects as data in `Config` (so `configDigest` covers them) or a new rules module with a `rulesVersion` bump; (2) per-pack Monte Carlo + best-response cycle (spec §9.4-9.5); (3) per-pack golden files. Save v1 needs no format change: the header's `preset` field names the pack and `configDigest` pins it; `decode` stays entitlement-free (P1), so a save of a paid pack still loads after a refund (P5) and the gate stays in `newRun`. A preset unknown to this build fails as `unknownPreset` (quarantined), which only happens with hand-moved files since iOS does not downgrade apps. `ContentCatalog` marks each new preset `.paid(productID)` or included-in-Full-Game.

## 6. Leaderboards and seed sharing (why they stay out)
- The seed fixes the deck and **every DOJ draw** (spec §5: 11 + 12 draws, independent of actions). With the seed in plaintext, a shared or weekly seed is fully foreknown by anyone who reads the file or the open engine rules.
- Scores are replay-verifiable (seed + action log + final hash), which is a good future basis for a server that re-plays submitted logs. But verification proves a log is legal, not that the player lacked foreknowledge.
- Options, all needing a backend or accepted foreknowledge: (a) server-held seeds and a server-side engine (the client never sees the seed; needs networking, contradicting offline); (b) public daily seed where everyone has the same foreknowledge, logs re-played server-side; (c) Game Center leaderboards with client-submitted scores (trivially spoofable; only friends-only boards are tolerable).
- Monetization must not depend on any of these. If boards ever ship, seed-replayed runs (M4) and DEBUG seeds are excluded, as spec §3.2 already excludes ad-assisted runs.

## 7. What playtest data would change the recommendation (decision gates)
Source: `tools/mve_ref/playtests/runs.jsonl` (`questionnaire.again`, `fun`, `clarity`, `minutes`, `seconds`, `status`, score) plus facilitator notes (hesitations, quarter Heat was understood). With 5-8 testers these are **qualitative signals, not rates**. Add one oral question at the end (not in the file, no personal data): "Would you pay once to keep playing? If yes, roughly how much?" Record as a range only.

| Gate | Signal | If true | If false |
|---|---|---|---|
| G1 Comprehension | most testers understood Heat by Q4-Q6 of run 1 and `clarity` median >= 3 | trial N = 3 is enough | fix onboarding first; if understanding only comes in run 2-3, raise N to 4-5 or gate by full runs completed rather than started |
| G2 Replay pull | most testers **chose** to start a 2nd run unprompted, `again` median >= 4 | keep B; M4 seed replay is worth building | replay value is weak with one deck: either A (premium, lower price) or invest in content (C) before charging; do not launch a trial nobody exhausts |
| G3 Session length | median `minutes` of run 1 <= 15 and run 2 <= 10 | keep "a full run in about 10 minutes" (spec §2) | marketing copy must not promise 10 min; do not shorten runs for monetization alone (8 quarters voids the tuning, spec §11 Q5) |
| G4 Fantasy fit (spec Q7) | testers who tried the Predatory/monopoly line still rated `fun` >= 3, or switched line and enjoyed it | (a) accept is fine for a paid product | a paid unlock will draw refunds/bad reviews: frame divestiture in UI, or take option (b) before charging; a trial helps players find this out before paying (argues against A) |
| G5 Willingness to pay | spoken answers mostly "yes" and cluster in a band | anchor the tier in that band (still H) | lower the tier, or keep the game free and treat it as a portfolio/validation release |
| G6 Loss feel | indicted/bankrupt testers still wanted to play again | no change | consider making the trial count only completed-or-lost runs, not abandoned ones |

Post-launch (no SDK): App Store Connect App Analytics proceeds and in-app purchase counts, and Apple's opt-in usage data; review text. Revisit the price after a fixed window chosen by the PO (H: 4-8 weeks); there is no basis for a target conversion rate yet.

## 8. Risks and open issues
| # | Risk | Mitigation |
|---|---|---|
| K1 | One scenario may feel thin after a few runs, so unlimited runs is weak value | G2; M4 seed replay; C later |
| K2 | Trial reset by reinstall | Accepted (no stakes); Keychain counter rejected as extra failure modes |
| K3 | StoreKit 2 offline entitlement behaviour assumed, not verified here | M2 manual airplane-mode device check; fallback: cache last verified `Transaction` id in memory per launch only, never as an unlock source |
| K4 | App Review rejects trial wording or missing restore | Paywall lists free vs paid; Restore on paywall and About; re-read Guideline 3.1.1/3.1.2 before submission |
| K5 | Gambling-adjacent optics (DOJ roll, bribery) | No paid randomness, no consumables, not Kids Category, honest questionnaire |
| K6 | Title/trademark collision blocks the store listing and product ids | Q6 before M0 store setup |
| K7 | Paid packs (C) cost a full tuning cycle each | Keep M5 deferred; B does not depend on it |
| K8 | A future feature quietly passes entitlement into the engine | M1 (f) neutrality test and lint (g) stay in the suite |
| K9 | Prices quoted in USD only | Use Apple price tiers; local prices set by Apple's equalisation |

## 9. Questions for the PO (max 8, recommendation first)
1. **Business model:** free download + 3-run trial + one "Full Game" non-consumable (B), or premium up front (A)? *Rec: B; fall back to A if G2 fails.*
2. **Trial size and counting:** 3 runs **started**, resets on reinstall accepted, in-progress run always resumable? *Rec: yes; revisit with G1/G6.*
3. **Price:** *Rec: USD 4.99 tier as a hypothesis, test band 3.99-6.99; decide after G5; no launch discount promises.*
4. **Unlock scope:** does Full Game include every scenario shipped in 1.x (spec §11 Q4)? *Rec: yes; sell future large expansions (if ever) as separate non-consumables, never as consumables.*
5. **Ads and rewarded ads:** *Rec: none at launch, and drop the spec §3.1 "preview next event card" reward (leaks the deck). No subscription, no leaderboards (P8).*
6. **Title and trademark:** *Rec: pick a distinct title (not "Plutocracy"); before reserving the App Store name and product ids, search USPTO, EUIPO and UK IPO in classes 9, 28 and 41, the App Store and Google Play for the name, and the domain; a paid clearance opinion if budget allows. Keep `com.example.plutocracy.mve` until then.*
7. **Age rating and category:** *Rec: answer Apple's age-rating questionnaire honestly (themes: political corruption, bribery; no simulated gambling since no money or prizes are wagered); not the Kids Category; expect a teen-level rating (H, confirm in App Store Connect); category Games > Strategy (or Simulation).*
8. **Session promise and Family Sharing:** keep 12 quarters and market "about 10 minutes, resumable" only if G3 passes; enable Family Sharing for the unlock? *Rec: yes to both.*

## 10. PO answers and store setup (filled in at M0)
- *pending*
