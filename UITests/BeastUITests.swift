import XCTest

/// One screen test for the first version: build a list, save it, run it to the end.
/// Everything is found by its identifier. Invented tasks only.
final class BeastUITests: XCTestCase {
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"] + extra
        app.launch()
        return app
    }

    func testBuildListAndRunIt() {
        let app = launch()
        XCTAssertTrue(app.buttons["newList"].waitForExistence(timeout: 10))
        app.buttons["newList"].tap()
        // 0.7: the + asks how the list is made.
        XCTAssertTrue(app.buttons["new-empty"].waitForExistence(timeout: 5))
        app.buttons["new-empty"].tap()
        let name = app.textFields["listName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Desk raid")
        let first = app.textFields["taskName-0"]
        first.tap(); first.typeText("Clear the desk")
        app.buttons["addTask"].tap()
        let second = app.textFields["taskName-1"]
        XCTAssertTrue(second.waitForExistence(timeout: 5))
        second.tap(); second.typeText("Wipe it")
        XCTAssertEqual(app.staticTexts["totalMinutes"].label, "6 min")
        app.buttons["editorSave"].tap()
        XCTAssertTrue(app.buttons["list-Desk raid"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["listCount"].label, "1 of 7 lists")

        app.buttons["start-Desk raid"].tap()
        XCTAssertTrue(app.buttons["runDone"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["runTask"].label, "Clear the desk")
        app.buttons["runDone"].tap()
        XCTAssertEqual(app.staticTexts["runTask"].label, "Wipe it")
        app.buttons["runSkip"].tap()
        XCTAssertTrue(app.buttons["summaryDone"].waitForExistence(timeout: 5))
        app.buttons["summaryDone"].tap()
        XCTAssertTrue(app.buttons["openSettings"].waitForExistence(timeout: 5))
        app.buttons["openSettings"].tap()
        XCTAssertTrue(app.buttons["openLog"].waitForExistence(timeout: 5))
        app.buttons["openLog"].tap()
        XCTAssertTrue(app.buttons["log-Desk raid"].waitForExistence(timeout: 5))
    }
}

/// 0.8: archive a list and bring it back. Invented lists ("-sample"); everything is found by its identifier.
final class ArchiveUITests: XCTestCase {
    func testArchiveAndBringBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-bottom"]   // "-bottom": the list page shows its lower half
        app.launch()
        let card = app.buttons["list-Desk clear-out"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["listCount"].label, "4 of 7 lists")
        XCTAssertFalse(app.buttons["archivedOpen"].exists)
        card.tap()
        XCTAssertTrue(app.buttons["archiveList"].waitForExistence(timeout: 5))
        app.buttons["archiveList"].tap()

        // Off the front page, not one of the seven, and the Archived button is there.
        XCTAssertTrue(app.buttons["archivedOpen"].waitForExistence(timeout: 5))
        XCTAssertFalse(card.exists)
        XCTAssertEqual(app.staticTexts["listCount"].label, "3 of 7 lists")
        app.buttons["archivedOpen"].tap()
        XCTAssertTrue(app.buttons["bringBack-Desk clear-out"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["removeArchived-Desk clear-out"].exists)
        app.buttons["bringBack-Desk clear-out"].tap()

        // Back on the front page; the archive is empty, so its page and its button are gone.
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["listCount"].label, "4 of 7 lists")
        XCTAssertFalse(app.buttons["archivedOpen"].exists)
    }
}
