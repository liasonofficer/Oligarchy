import XCTest

@MainActor
final class PlutocracyUITests: XCTestCase {
    override func setUp() async throws { continueAfterFailure = false }

    private func launch(reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (reset ? ["-uiTestResetStore"] : []) + ["-uiTestSeed", "7"]
        app.launch()
        return app
    }

    /// Screenshots go to $PLUTOCRACY_SHOT_DIR (pass TEST_RUNNER_PLUTOCRACY_SHOT_DIR to xcodebuild) or a temp
    /// directory. Failing to create the directory or write the file fails the test; each shot is also attached.
    private func shot(_ app: XCUIApplication, _ name: String, file: StaticString = #filePath, line: UInt = #line) {
        let env = ProcessInfo.processInfo.environment["PLUTOCRACY_SHOT_DIR"]
        let dir = URL(fileURLWithPath: (env?.isEmpty == false ? env! : NSTemporaryDirectory()), isDirectory: true)
        let png = app.screenshot()
        let att = XCTAttachment(screenshot: png)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try png.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("could not write screenshot \(name) to \(dir.path): \(error)", file: file, line: line)
        }
    }

    /// Scrolls content up by about a quarter screen (a full swipe can jump over a whole row at large text sizes).
    private func nudge(_ app: XCUIApplication) {
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
        let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.38))
        from.press(forDuration: 0.05, thenDragTo: to)
    }

    /// Lists are lazy: scroll until the element is hittable.
    private func reveal(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let b = app.buttons[id]
        var n = 0
        while !(b.exists && b.isHittable) && n < 100 { nudge(app); n += 1 }
        return b
    }

    /// Scrolls until a static text is hittable (lists are lazy).
    private func revealText(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let t = app.staticTexts[id]
        var n = 0
        while !(t.exists && t.isHittable) && n < 100 { nudge(app); n += 1 }
        return t
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = reveal(app, id)
        if !b.exists { shot(app, "v9-fail-\(id)") }
        let seen = app.buttons.allElementsBoundByIndex.map(\.identifier).joined(separator: ",")
        XCTAssertTrue(b.waitForExistence(timeout: 5), "missing \(id); buttons: \(seen)", file: file, line: line)
        b.tap()
    }

    func testPlayOneQuarter() {
        let app = launch()
        // The start screen must be settled and the button hittable before the tap. Measured (30 runs, cold and
        // warm simulator): New Run -> Q1 card takes well under 1 s in the app, so a miss here means the
        // simulator or host stalled, not the app; the longer timeout absorbs that and the diagnostics say which.
        let newRun = app.buttons["start.newRun"]
        XCTAssertTrue(newRun.waitForExistence(timeout: 15), "start screen never appeared")
        XCTAssertTrue(newRun.isHittable)
        tap(app, "start.newRun")

        // Event
        let title = app.staticTexts["event.title"]
        if !title.waitForExistence(timeout: 15) {
            shot(app, "fail-event-title")
            XCTFail("event.title missing 15 s after New Run; start.newRun still present: \(newRun.exists); "
                + "error screen: \(app.buttons["error.newRun"].exists); "
                + "buttons: \(app.buttons.allElementsBoundByIndex.map(\.identifier))")
        }
        shot(app, "v8-event")
        let a = app.buttons["event.option.A"]
        XCTAssertTrue(a.exists)
        let choice = a.isEnabled ? a : app.buttons["event.option.B"]
        XCTAssertTrue(choice.isEnabled)
        choice.tap()

        // Finance: amount sheet, then end finance
        XCTAssertTrue(app.staticTexts["finance.header"].waitForExistence(timeout: 5))
        let borrow = app.buttons["row.borrow"]
        if borrow.isEnabled {
            borrow.tap()
            XCTAssertTrue(app.buttons["amount.chip.max"].waitForExistence(timeout: 5))
            shot(app, "v8-amount-sheet")
            app.buttons["amount.chip.min"].tap()
            app.buttons["amount.cancel"].tap()
        }
        shot(app, "v8-finance")
        tap(app, "row.endFinance")

        // Actions: lobby with the min amount
        XCTAssertTrue(app.staticTexts["actions.header"].waitForExistence(timeout: 5))
        shot(app, "v8-actions")
        let lobby = reveal(app, "row.lobby")
        XCTAssertTrue(lobby.isEnabled)
        lobby.tap()
        XCTAssertTrue(app.buttons["amount.chip.min"].waitForExistence(timeout: 5))
        app.buttons["amount.chip.min"].tap()
        app.buttons["amount.confirm"].tap()

        // Still in actions; advance
        XCTAssertTrue(app.staticTexts["actions.header"].waitForExistence(timeout: 5))
        tap(app, "row.advance")

        XCTAssertTrue(app.staticTexts["summary.title"].waitForExistence(timeout: 5))
        shot(app, "v8-summary")
    }

    // MARK: V9 helpers

    private func exists(_ app: XCUIApplication, _ id: String, timeout: TimeInterval = 5) -> Bool {
        let ok = app.staticTexts[id].waitForExistence(timeout: timeout)
        if !ok { shot(app, "v9-fail-wait-\(id)") }
        return ok
    }

    /// Event: option B (A when B is greyed).
    private func chooseEvent(_ app: XCUIApplication) {
        XCTAssertTrue(exists(app, "event.title"))
        let b = reveal(app, "event.option.B")
        XCTAssertTrue(b.exists)
        let pick = b.isEnabled ? b : reveal(app, "event.option.A")
        XCTAssertTrue(pick.isEnabled)
        pick.tap()
        // A tap that lands during the screen transition can be lost: retry while the event card is still up.
        for _ in 0..<2 where !app.staticTexts["finance.header"].waitForExistence(timeout: 3) {
            guard pick.exists, pick.isHittable else { break }
            pick.tap()
        }
    }

    private func endFinance(_ app: XCUIApplication) {
        XCTAssertTrue(exists(app, "finance.header"))
        tap(app, "row.endFinance")
    }

    private func advance(_ app: XCUIApplication) {
        XCTAssertTrue(exists(app, "actions.header"))
        tap(app, "row.advance")
        XCTAssertTrue(exists(app, "summary.title"))
    }

    /// Continues past the summary. Returns true when the run is over (run-over screen shown).
    private func continueSummary(_ app: XCUIApplication) -> Bool {
        tap(app, "summary.continue")
        if app.staticTexts["runover.headline"].waitForExistence(timeout: 3) { return true }
        XCTAssertTrue(exists(app, "event.title"))
        return false
    }

    /// Plays from the start screen to run-over (always option B / end finance / advance). Returns quarters played.
    @discardableResult
    private func playToRunOver(_ app: XCUIApplication, onSummary: (() -> Void)? = nil) -> Int {
        tap(app, "start.newRun")
        var played = 0
        for q in 1...12 {
            chooseEvent(app)
            endFinance(app)
            advance(app)
            played = q
            if q == 1 { onSummary?() }
            if continueSummary(app) { return played }
        }
        XCTFail("run did not reach run-over after 12 quarters")
        return played
    }

    // MARK: V9 tests

    func testAmountFieldEdgeCases() {
        let app = launch()
        tap(app, "start.newRun")
        chooseEvent(app)
        endFinance(app)
        XCTAssertTrue(app.staticTexts["actions.header"].waitForExistence(timeout: 10))
        let lobby = reveal(app, "row.lobby")
        XCTAssertTrue(lobby.isEnabled)
        lobby.tap()
        let field = app.textFields["amount.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        let confirm = app.buttons["amount.confirm"]
        XCTAssertTrue(confirm.isEnabled)  // starts at the minimum

        field.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5), "keyboard did not appear")
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        XCTAssertEqual(field.value as? String ?? "", "Amount")  // placeholder: empty
        XCTAssertFalse(confirm.isEnabled, "empty text must disable Confirm")

        field.typeText("999999999999")
        XCTAssertFalse(confirm.isEnabled, "over-range text must disable Confirm")
        app.buttons["amount.cancel"].tap()
    }

    func testKillAfterAdvanceResumesPostAdvance() {
        var app = launch()
        tap(app, "start.newRun")
        chooseEvent(app)
        endFinance(app)
        advance(app)
        let cash = app.staticTexts["summary.cash"].label
        XCTAssertFalse(cash.isEmpty)
        app.terminate()

        app = launch(reset: false)
        XCTAssertTrue(exists(app, "summary.title"), "resume after a kill following advance must show the summary")
        XCTAssertEqual(app.staticTexts["summary.cash"].label, cash, "same post-advance state")
        // Continuing lands on the next quarter's event card.
        XCTAssertFalse(continueSummary(app))
        XCTAssertTrue(app.staticTexts["event.title"].exists)
    }

    func testKillMidFinanceNextQuarterShowsNoSummary() {
        var app = launch()
        tap(app, "start.newRun")
        chooseEvent(app)
        endFinance(app)
        advance(app)
        XCTAssertFalse(continueSummary(app))      // quarter 2 event card
        chooseEvent(app)
        XCTAssertTrue(exists(app, "finance.header"))
        app.terminate()

        app = launch(reset: false)
        XCTAssertTrue(exists(app, "finance.header"), "resume mid-finance shows finance")
        XCTAssertFalse(app.staticTexts["summary.title"].exists, "no summary mid-quarter")
    }

    func testFullRunReachesRunOver() {
        let app = launch()
        let q = playToRunOver(app)
        XCTAssertGreaterThanOrEqual(q, 1)
        XCTAssertTrue(app.staticTexts["runover.headline"].exists)
        XCTAssertTrue(app.staticTexts["runover.score"].label.hasPrefix("Final score, "))
        shot(app, "v9-runover-check")
        for (bot, expected) in [("conservative", "$95.03M"), ("political_v3", "$162.54M"), ("aggressive_v5", "$156.77M")] {
            let y = revealText(app, "runover.yardstick.\(bot)")
            XCTAssertTrue(y.exists, "missing yardstick \(bot)")
            XCTAssertTrue(y.label.contains("million dollars"), y.label)
            XCTAssertTrue(y.label.contains(expected.dropFirst().dropLast()), "\(y.label) should contain \(expected)")
        }
        tap(app, "runover.back")
        tap(app, "start.history")
        let rows = app.descendants(matching: .any).matching(identifier: "history.row")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 5), "history row missing")
        XCTAssertEqual(rows.count, 1)
    }

    /// Key numbers are reachable through their spoken accessibility label.
    func testKeyNumbersReachableByLabel() {
        let app = launch()
        tap(app, "start.newRun")
        XCTAssertTrue(exists(app, "event.title"))
        let prefixes = ["Cash, ", "Debt, ", "Antitrust Risk, ", "Influence, "]
        for p in prefixes {
            let m = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", p)).firstMatch
            XCTAssertTrue(m.waitForExistence(timeout: 5), "no key number labelled \(p)")
            let label = m.label
            XCTAssertTrue(app.staticTexts[label].exists, "app.staticTexts[\(label)] not reachable")
        }
        let cash = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Cash, '")).firstMatch.label
        XCTAssertNotNil(cash.range(of: #"^Cash, -?[0-9,]+\.[0-9]{2} million dollars$"#, options: .regularExpression), cash)

        // Summary numbers too.
        chooseEvent(app)
        endFinance(app)
        advance(app)
        for id in ["summary.cash", "summary.heat", "summary.score"] {
            let label = revealText(app, id).label
            XCTAssertFalse(label.isEmpty)
            XCTAssertTrue(app.staticTexts[label].exists, "summary label \(label) not reachable")
        }
    }

    /// Screenshot capture for the accessibility/dark-mode review (run with simctl content_size / appearance set).
    func testCaptureScreens() {
        let app = launch()
        tap(app, "start.newRun")
        chooseEvent(app)
        XCTAssertTrue(exists(app, "finance.header"))
        let borrow = app.buttons["row.borrow"]
        if borrow.isEnabled {
            borrow.tap()
            XCTAssertTrue(app.buttons["amount.cancel"].waitForExistence(timeout: 5))
            let min = reveal(app, "amount.chip.min")
            XCTAssertTrue(min.exists)
            min.tap()
            shot(app, "v9-amount-sheet")
            app.buttons["amount.cancel"].tap()
        }
        shot(app, "v9-finance")
        app.buttons["status.strip"].tap()
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        shot(app, "v9-dashboard")
        app.swipeUp()
        shot(app, "v9-dashboard-2")
        app.buttons["Done"].tap()
        endFinance(app)
        advance(app)
        shot(app, "v9-summary")
        app.swipeUp()
        shot(app, "v9-summary-2")
        app.swipeDown()
        if continueSummary(app) { shot(app, "v9-runover"); return }
        for _ in 2...12 {
            chooseEvent(app); endFinance(app); advance(app)
            if continueSummary(app) { break }
        }
        XCTAssertTrue(exists(app, "runover.headline"))
        shot(app, "v9-runover")
    }
}
