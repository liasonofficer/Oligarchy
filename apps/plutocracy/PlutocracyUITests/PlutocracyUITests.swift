import XCTest

@MainActor
final class PlutocracyUITests: XCTestCase {
    private let shots = "/private/tmp/claude-501/-Users-thaariq-Documents-gamefy-app/d2e49075-795d-4a4b-a39a-460ce2086a47/scratchpad"

    override func setUp() async throws { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTestResetStore", "-uiTestSeed", "7"]
        app.launch()
        return app
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(shots)/\(name).png"))
    }

    /// Lists are lazy: scroll until the element is hittable.
    private func reveal(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        let b = app.buttons[id]
        var n = 0
        while !(b.exists && b.isHittable) && n < 8 { app.swipeUp(); n += 1 }
        return b
    }

    private func tap(_ app: XCUIApplication, _ id: String, file: StaticString = #filePath, line: UInt = #line) {
        let b = reveal(app, id)
        XCTAssertTrue(b.waitForExistence(timeout: 5), "missing \(id)", file: file, line: line)
        b.tap()
    }

    func testPlayOneQuarter() {
        let app = launch()
        tap(app, "start.newRun")

        // Event
        XCTAssertTrue(app.staticTexts["event.title"].waitForExistence(timeout: 5))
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
}
