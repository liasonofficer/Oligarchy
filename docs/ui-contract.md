# UI contract: front end / back end split

Applies to `apps/plutocracy/Plutocracy/*.swift` (UI side) and `Packages/`, `tools/` (back end). Statements are
checkable in the repo; `scripts/check_ui_change.sh` enforces those marked (script check x).

## 1. Ownership

| Area | Owner | Notes |
|---|---|---|
| `Packages/MVEEngine` | Claude | Rules engine. The UI never imports it. |
| `Packages/PlutocracyCore` (GameController, SaveStore/RunHistory stores, presenters, `Fmt`, `Names`, `ReasonText`) | Claude | All game math, wording of numbers and reasons. |
| `tools/mve_ref` | Claude | Python reference; presenters mirror its `play.py`. |
| `apps/plutocracy/Plutocracy/*.swift` look and feel (layout, colors, fonts, spacing, animation, view composition) | Gemini | Behaviour listed in sections 2 to 5 must stay intact. |
| `apps/plutocracy/Plutocracy/Theme.swift`, assets | Gemini | Design tokens, see section 6. Currently unwired. |
| `apps/plutocracy/project.yml`, `Plutocracy.xcodeproj` | Gemini for new files only | Regenerate with `xcodegen generate` (in `apps/plutocracy`); commit the result. |
| `apps/plutocracy/PlutocracyUITests` | Claude | A UI change that needs a test change goes through a Change request. |
| `docs/ui-contract.md`, `scripts/check_ui_change.sh`, `CLAUDE.md` | Claude | Gemini may edit only `docs/ui-contract.md` (the Change request list) in a UI PR. |

## 2. What the UI receives

Views get a `GameController` (`@Observable`, `@MainActor`, `Packages/PlutocracyCore/.../GameController.swift`)
and build presenter models from `controller.snapshot` / `controller.legal` / `controller.summary`
(see `RootView.swift`). Those three are engine values (`GameState`, `LegalActions`, `AdvanceRecord`): views treat
them as opaque and only pass them to presenter initialisers. Do not read fields off them.

### GameController published (read-only) properties
`screen: Screen`, `snapshot: GameState?`, `legal: LegalActions?`, `currentHash: String?`, `actionCount: Int`,
`summary: AdvanceRecord?` (only on the quarter summary screen), `lastEvents: [Event]`,
`lastRejection: RejectReason?`, `isCommitting: Bool`, `inputEnabled: Bool`, `hasSave: Bool`,
`lastAdvance: AdvanceRecord?`.

`Screen`: `.start(StartInfo)`, `.event`, `.finance`, `.actions`, `.quarterSummary`, `.runOver(RunOverInfo)`,
`.error(String)`. `StartInfo { restoreFailureCode: String? }`. `RunOverInfo { score, status: RunStatus, quarter, finalHash }`.

### Actions views may call (all input goes through these)
`resume()`, `newRun()`, `abandon()`, `perform(_ action: Action)`, `dismissSummary()`, `dismissError()`,
`returnToStart()`. `perform` ignores input while `isCommitting`. Actions come from presenter rows
(`MenuRow.action`, `EventOptionModel.action`) or, for amount rows, `.borrow(n)`, `.repay(n)`, `.lobby(n)` built
from the amount sheet (`AmountVerb`). History is read through `FileRunHistoryStore.records()` into `HistoryModel`.

### Presenter / display models (Packages/PlutocracyCore/Sources/PlutocracyCore)
All are `Equatable, Sendable`. Money fields are Int in $1k units; `*Text` fields are already formatted.

| Type (file) | Fields |
|---|---|
| `DashboardModel` (PresentersDashboard) | quarter, quarters, phase, phaseKey: PhaseKey, score, cash, debt, dMax, influence, heat, indictHeat, riskLevel: RiskLevel, indictLine, dojBp, dojLine, dojNote, agShiftNote?, ap, apMax, financeActions, financeCap, activeEffects[String], firms[FirmRowModel], offices[OfficeRowModel], labels: VoiceOverLabels; computed cashText, debtText, dMaxText, scoreText, apLine. Init: `DashboardModel(GameState)` |
| `PhaseKey` | enum: event, finance, actions, rivals, settlement, riskAndDoj, runOver. Switch on this; `phase` is display text only |
| `RiskLevel` | enum: calm (no effects), watched (seats and interest dearer), investigation (a DOJ probe can happen), indicted. Colour the risk number and gauge from this; do not compute thresholds in views |
| `FirmRowModel` | index, name, shareBp, share, seats, seatsText, value, valueText, stance, status, timers[String], timersText (Identifiable by index) |
| `OfficeRowModel` | index, name, held, loyalty, retainerOn, retainerCost, retainerText, usesText, usedThisQuarter, tenure, cooldown, captureCost, detail (Identifiable by index) |
| `VoiceOverLabels` | cash, debt, dMax, influence, heat, doj, score (spoken strings) |
| `EventCardModel` (PresentersMenus) | card, name, title, options[EventOptionModel]. Init: `EventCardModel(LegalActions)` (failable) |
| `EventOptionModel` | choice, title, effects[String], costText?, action, isAvailable, reason?, reasonText? (id = choice) |
| `FinanceMenuModel` | actionsLeft, header, sections[MenuSection], rows. Init: `(LegalActions, state: GameState)` (failable) |
| `ActionsMenuModel` | ap, header, sections[MenuSection], rows. Init: `(LegalActions, state: GameState)` (failable) |
| `MenuSection` | title, rows[MenuRow] |
| `MenuRow` | id, title, action?, amount: AmountSpec?, targets[MenuRow], isAvailable, reason?, reasonText?, isGreyed |
| `AmountSpec` | verb: AmountVerb (borrow, repay, lobby), range: ClosedRange<Int>?, rangeText |
| `QuarterSummaryModel` (PresentersSummary) | quarter, title, shareChanges[ShareChange], profits[String], retainersPaid[String], cashBefore/After, debtBefore/After, heatBefore/After, eventLines[String], dojLine?, indicted, indictmentLine?, score, lines[String]; computed cashLine, heatLine. Init: `(AdvanceRecord)` |
| `ShareChange` | firm, before, after, text |
| `RunOverModel` | status, headline, score, scoreText, finalPosition, yardsticks[Yardstick], yardstickNote, comparison. Init: `(GameState)` |
| `Yardstick` (Presenters) | label, bot, median |
| `HistoryModel` / `HistoryRowModel` | rows (newest first), bestScoreText?, emptyText / finalHash, date, status, quarterText, scoreText, accessibilityLabel |
| `Fmt`, `Names`, `ReasonText`, `VoiceOver`, `Yardsticks`, `EventText` (Presenters, PresentersSummary) | static formatting and wording helpers: `Fmt.int/money/signedMoney/signedInt/pct/spokenMoney/firmName/date`, `VoiceOver.cash/debt/dMax/influence/heat/doj/score` |

Known gap: `Exact` (`ScreenViews.swift`) formats exact thousand-dollar text in the app; leave it as is and
request a presenter (section 9) if it needs to grow.

## 3. Accessibility identifiers (MUST NOT CHANGE)

UI tests in `apps/plutocracy/PlutocracyUITests/PlutocracyUITests.swift` and the checker (d) depend on these.
Renaming, removing or re-targeting one needs a Change request. Angle-bracket ids are dynamic (the checker
matches the literal prefix). Keep element types (buttons stay buttons, text stays text) as the tests query them.

<!-- ids:begin -->
| Identifier | Screen | Element |
|---|---|---|
| `start.resume` | Start | Resume button (only when a save exists) |
| `start.newRun` | Start | New Run button |
| `start.howTo` | Start | How to play button |
| `start.history` | Start | Run history link |
| `howto.sheet` | How to play sheet | sheet root |
| `howto.done` | How to play sheet | Done button |
| `history.empty` | Run history | empty text |
| `history.best` | Run history | best finished run text |
| `history.row` | Run history | one row per record |
| `status.strip` | Run screens | top status strip button (opens dashboard sheet) |
| `event.title` | Event | card title text |
| `event.option.<choice>` | Event | option button (choice "A" / "B") |
| `finance.header` | Finance | header text |
| `actions.header` | Actions | header text |
| `row.<id>` | Finance, Actions | menu row button; id is `MenuRow.id` (borrow, repay, stance-i-s, stance-i, retainer-o, endFinance, lobby, seat-f, capture-o, reinforce-o, audit, audit-f, quash, subsidy, prSpin, advance) |
| `amount.exactRange` | Amount sheet | exact range text |
| `amount.value` | Amount sheet | formatted value text |
| `amount.exact` | Amount sheet | exact value text |
| `amount.stepper` | Amount sheet | stepper |
| `amount.field` | Amount sheet | digits text field |
| `amount.chip.<min\|half\|max>` | Amount sheet | quick-amount buttons (ids min, half, max) |
| `amount.cancel` | Amount sheet | Cancel button |
| `amount.confirm` | Amount sheet | Confirm button |
| `summary.title` | Quarter summary | title text |
| `summary.cash` | Quarter summary | cash and debt line |
| `summary.heat` | Quarter summary | heat line |
| `summary.score` | Quarter summary | score line |
| `summary.continue` | Quarter summary | Continue button |
| `runover.headline` | Run over | headline text |
| `runover.score` | Run over | final score text |
| `runover.position` | Run over | final position text |
| `runover.yardstick.<bot>` | Run over | one text per yardstick (bot: conservative, political_v3, aggressive_v5) |
| `runover.comparison` | Run over | comparison text |
| `runover.back` | Run over | Back to start button |
| `error.code` | Error | error code text |
| `error.retry` | Error | Retry button |
| `error.newRun` | Error | Start a new run button |
| `error.newRun.confirm` | Error | confirmation dialog destructive button |
<!-- ids:end -->

Tests also rely on two visible strings: the amount field placeholder `Amount` and the dashboard sheet's `Done` button.

## 4. accessibilityLabel rules

- Labels for money and the seven key numbers come from the presenters: `DashboardModel.labels`
  (`VoiceOverLabels`), `VoiceOver.*`, `Fmt.spokenMoney`, `HistoryRowModel.accessibilityLabel`. Do not write
  your own spoken-number strings.
- A greyed row reads `"<title>. Unavailable: <reasonText>"` (`MenuRowView`, `EventView`); keep that form.
- Compound rows stay one accessibility element with an explicit label, so section 3 identifiers stay unique.
- Visible text may be restyled; the spoken label must still carry the same information.

## 5. Rules for the UI side

1. No game math and no number formatting in views. Use `Fmt` and the presenter `*Text` fields.
2. Greyed rows and their reason text come from presenters (`MenuRow.isGreyed`, `reasonText`); never decide
   availability or write a reason in a view.
3. All input goes through `GameController` (section 2). Views hold no game state beyond transient UI state
   (sheet visibility, text field contents).
4. Never `import MVEEngine`; never mention `GameSession` (script check b). Import `PlutocracyCore` and SwiftUI only.
5. DEBUG-only launch arguments (`-uiTestResetStore`, `-uiTestSeed`) live in `AppEnvironment.swift` under `#if DEBUG`
   and stay there. Do not add launch-argument handling outside `#if DEBUG`.
6. Support Dynamic Type up to accessibility-extra-extra-extra-large (`.accessibility5`) and dark mode: no fixed
   font sizes, no hard-coded light-only colors, text must not truncate at the largest size (existing adaptive
   layouts: `AdaptiveStack`, `StripGrid`, `KeyValueRow`).
7. Float rule (narrowed): app code may not use `Double`, `Float` or `CGFloat` for game values. Mechanically
   (script check c): these types may appear only in `Theme.swift`, or on a line carrying a `// layout` or
   `// visual` comment marker. Use the marker only for pure layout or visual quantities (spacing, radius,
   opacity, gauge fill fraction), never for money, Heat, shares or scores.
8. Do not edit `Packages/`, `tools/`, `scripts/` or `CLAUDE.md` in a UI PR (script check a).

## 6. Theme.swift

`Theme.swift` holds design tokens: `Theme.Palette` (background, surface, accent, positive, negative, warning,
textPrimary, textSecondary, heatLow, heatMid, heatHigh), `Theme.Typography` (Dynamic Type text styles),
`Theme.Spacing`, `Theme.Radius` (`// layout`). Gemini restyles here; adopt tokens screen by screen without
changing behaviour or identifiers.

## 7. Branches and merging

UI work happens on a `ui/<name>` branch, never on `main`; open a PR to `main`; the user merges. Claude does
not edit views on these branches unless asked. Backend changes land on `main` first and UI branches rebase on them.

## 8. Definition of Done (before opening a PR)

- [ ] Work is on a `ui/<name>` branch; only files under `apps/plutocracy/` (and, if needed, `docs/ui-contract.md`) changed.
- [ ] `scripts/check_ui_change.sh` passes (checks a to f: scope, no engine import, float rule, identifiers, xcodegen no-op, Debug build with no new warnings).
- [ ] `scripts/check_ui_change.sh --ui-tests` passes (about 13 minutes) when views or identifiers changed.
- [ ] New Swift files added through `xcodegen generate`; regenerated `.xcodeproj` committed.
- [ ] Checked at default size, at accessibility-extra-extra-extra-large, and in dark mode.
- [ ] Any needed backend change is filed under Change request (section 9), not worked around in a view.

## 9. Change request

To ask for a presenter field, controller action, identifier change or test change, add an entry to the list
below in your PR. Claude answers it by changing `Packages/` or the tests and updating this contract in the same commit.

Template:

```
### CR-<n>: <short title>
- Screen / view:
- Need (what the view must show or do):
- Why a view cannot do it (math, formatting, state, reason text):
- Proposed shape (type and field names, optional):
- Status: open | accepted | done (commit)
```

List:

### CR-1: UI tests for office-first run screen (`OfficeRunView`)
- Screen / view: `OfficeRunView` (main screen for `.event`, `.finance`, `.actions`, `.quarterSummary`) and `DashboardView`.
- Need (what the view must show or do): All 38 contract accessibility identifiers in §3 are preserved. In Office mode (default at non-AX sizes), `row.borrow`/`row.repay` live inside `office.bank`, stances (`row.stance-*`) inside `office.object.computer`, seats (`row.seat-*`) inside `office.object.folders`, retainers and political actions (`row.retainer-*`, `row.lobby`, `row.capture-*`, `row.reinforce-*`, `row.audit`, `row.quash`, `row.subsidy`, `row.prSpin`) inside `office.object.phone`, and event options (`event.option.A/B`) inside `office.object.newspaper`. `row.endFinance` ("End Finance") and `row.advance` ("Settle Quarter") are direct dock buttons (unique in the view hierarchy), and advancing into `.quarterSummary` opens the quarter summary sheet (`summary.*`) automatically (also re-openable via `office.object.calendar`). The `office.mode.office` / `office.mode.plainList` toggle lives in the top navigation bar and persists via `UserDefaults` (`-uiTestResetStore` resets it to Office mode). `DashboardView` is opened via `status.strip` or `office.object.whiteboard` (no duplicate toolbar buttons or second office inside Dashboard).
- Why a view cannot do it (math, formatting, state, reason text): The UI test suite (`PlutocracyUITests.swift`) is maintained outside the UI scope and currently taps `row.borrow` and `row.lobby` directly after `start.newRun` without opening `office.bank` / `office.object.phone` / `office.object.newspaper` or tapping `office.mode.plainList`.
- Proposed shape (type and field names, optional): Update `PlutocracyUITests` (`testPlayOneQuarter`, `testAmountFieldEdgeCases`, `testKeyNumbersReachableByLabel`, `testCaptureScreens`) to either open the office controls (`office.bank` -> `row.borrow`, direct dock `row.endFinance`/`row.advance`, `office.object.phone` -> `row.lobby`, `office.object.newspaper` -> `event.option.A`/`B`, expecting `summary.*` to open automatically after `row.advance`) or tap `office.mode.plainList` at the start of plain-list flows.
- Status: open
