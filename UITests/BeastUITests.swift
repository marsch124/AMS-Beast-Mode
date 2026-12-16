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

/// 0.9: a list set for one day with a start time moves to Archived after it was run to its end; the summary says so, with Undo.
final class ArchiveAfterRunUITests: XCTestCase {
    func testOneOffListMovesToArchivedAndUndo() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        XCTAssertTrue(app.buttons["newList"].waitForExistence(timeout: 10))
        app.buttons["newList"].tap()
        XCTAssertTrue(app.buttons["new-empty"].waitForExistence(timeout: 5))
        app.buttons["new-empty"].tap()
        let name = app.textFields["listName"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap(); name.typeText("Trip prep")
        let first = app.textFields["taskName-0"]
        first.tap(); first.typeText("Pack the bag")
        // A start time (Repeat stays Never; in screen tests it is 23:59, so its one day is today). Only such a list moves by itself.
        let time = app.switches["hasTime"]
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        time.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["startsEnds"].waitForExistence(timeout: 5))
        app.buttons["editorSave"].tap()
        XCTAssertTrue(app.buttons["start-Trip prep"].waitForExistence(timeout: 5))
        app.buttons["start-Trip prep"].tap()
        XCTAssertTrue(app.buttons["runDone"].waitForExistence(timeout: 5))
        app.buttons["runDone"].tap()

        // The summary says it moved; behind it the list is off the front page.
        let line = app.descendants(matching: .any)["movedToArchived"]
        XCTAssertTrue(line.waitForExistence(timeout: 5))
        let undo = app.buttons["movedToArchivedUndo"]
        XCTAssertTrue(undo.exists)
        undo.tap()
        // Undo: the line goes, and the list is back on the front page.
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: line)
        waitForExpectations(timeout: 5)
        app.buttons["summaryDone"].tap()
        XCTAssertTrue(app.buttons["list-Trip prep"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["listCount"].label, "1 of 7 lists")
        XCTAssertFalse(app.buttons["archivedOpen"].exists)
    }
}

/// 0.10: Run again — an archived one-day list gets a new day on its page, and Save brings it back.
final class RunAgainUITests: XCTestCase {
    func testRunAgainBringsTheListBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-sample", "-archivedOne"]   // one invented archived one-off (one day, 18:00)
        app.launch()
        XCTAssertTrue(app.buttons["archivedOpen"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["listCount"].label, "4 of 7 lists")
        app.buttons["archivedOpen"].tap()
        XCTAssertTrue(app.buttons["runAgain"].waitForExistence(timeout: 5))
        app.buttons["runAgain"].tap()

        // Its page, as a draft: today or tomorrow at 18:00, whatever the hour of this test. Save brings it back.
        XCTAssertTrue(app.staticTexts["editorTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["editorTitle"].label, "RUN AGAIN")
        XCTAssertFalse(app.buttons["startFromEditor"].exists)
        app.buttons["editorSave"].tap()

        XCTAssertTrue(app.buttons["list-Before a trip"].waitForExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["listCount"].label, "5 of 7 lists")
        XCTAssertFalse(app.buttons["archivedOpen"].exists)
    }
}
