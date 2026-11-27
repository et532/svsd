import XCTest

/// M3 item actions: long-press a tag, to-do or moment on a profile. Delete shows an Undo toast; nothing is stored as deleted
/// until the toast ends, so killing the app before that keeps the item (those tests use a real on-disk store).
final class ItemActionsUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func shot(_ app: XCUIApplication, _ name: String) {
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png")) }
    }

    /// Scrolls the lazy A-Z Connections list until the row for `name` is on screen.
    func scrollTo(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS ', ' AND NOT label CONTAINS 'Reach out'"))
        var tries = 0
        while !row.isHittable && tries < 40 {
            tries += 1
            if let first = rows.allElementsBoundByIndex.first?.label, first > name { app.swipeDown() } else { app.swipeUp(velocity: .fast) }
        }
        // a fast swipe leaves the list coasting, and a tap on a moving row only stops it: wait until the row rests
        var last = row.frame; for _ in 0..<20 { Thread.sleep(forTimeInterval: 0.4); if row.frame == last { break }; last = row.frame }
        return row
    }

    /// Jordan Lee's profile. `disk` uses the real store (samples loaded once), so a relaunch really reads what was saved.
    func openJordan(disk: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = (disk ? [] : ["-PeeplInMemory", "YES"]) + ["-PeeplSkipOnboarding", "YES", "-PeeplToastSeconds", disk ? "120" : "5", "-PeeplAPIBase", "http://127.0.0.1:9"]
        app.launch()
        if disk, app.buttons["Try with sample people"].waitForExistence(timeout: 10) { app.buttons["Try with sample people"].tap() }
        XCTAssertTrue(app.buttons["Connections"].waitForExistence(timeout: 30)); app.buttons["Connections"].tap()
        let row = scrollTo(app, "Jordan Lee"); XCTAssertTrue(row.isHittable, app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | ")); row.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 40))
        return app
    }

    func tag(_ app: XCUIApplication) -> XCUIElement { app.staticTexts["climate tech"] }
    func todo(_ app: XCUIApplication) -> XCUIElement { app.buttons["Intro to Priya for battery data"] }
    func moment(_ app: XCUIApplication, _ title: String = "Coffee near Union Square") -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }

    /// Rows far from the screen are not in the accessibility tree: give it a moment, then scroll down, then back up, until `el` shows.
    func reveal(_ app: XCUIApplication, _ el: XCUIElement) {
        if el.waitForExistence(timeout: 8) { return }
        for _ in 0..<4 where !el.exists { app.swipeUp() }
        for _ in 0..<8 where !el.exists { app.swipeDown() }
    }

    /// Long-presses `el`, taps the menu item.
    func choose(_ app: XCUIApplication, _ el: XCUIElement, _ item: String, shot name: String? = nil) {
        reveal(app, el)
        XCTAssertTrue(el.waitForExistence(timeout: 10)); el.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons[item].waitForExistence(timeout: 5), app.debugDescription)
        if let name { shot(app, name) }
        app.buttons[item].tap()
    }

    func clearAndType(_ field: XCUIElement, _ text: String) {
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: ((field.value as? String) ?? "").count + 2))
        field.typeText(text)
    }

    // MARK: tag

    func testTagRemoveThenUndo() {
        let app = openJordan()
        choose(app, tag(app), "TagRemove", shot: "m3-tag-menu")
        XCTAssertTrue(tag(app).waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["UndoButton"].waitForExistence(timeout: 5)); shot(app, "m3-undo-toast")
        app.buttons["UndoButton"].tap()
        XCTAssertTrue(tag(app).waitForExistence(timeout: 5))
    }

    func testTagRemoveThenKillKeepsTag() {
        let app = openJordan(disk: true)
        choose(app, tag(app), "TagRemove")
        XCTAssertTrue(tag(app).waitForNonExistence(timeout: 5))
        app.terminate()
        let again = openJordan(disk: true)
        XCTAssertTrue(tag(again).waitForExistence(timeout: 10), "killed before the toast ended: still there")
    }

    // MARK: to-do

    func testTodoDeleteThenUndo() {
        let app = openJordan()
        choose(app, todo(app), "TodoDelete", shot: "m3-todo-menu")
        XCTAssertTrue(todo(app).waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["UndoButton"].waitForExistence(timeout: 5)); app.buttons["UndoButton"].tap()
        XCTAssertTrue(todo(app).waitForExistence(timeout: 5))
    }

    func testTodoDeleteThenKillKeepsTodo() {
        let app = openJordan(disk: true)
        choose(app, todo(app), "TodoDelete")
        XCTAssertTrue(todo(app).waitForNonExistence(timeout: 5))
        app.terminate()
        XCTAssertTrue(todo(openJordan(disk: true)).waitForExistence(timeout: 10), "killed before the toast ended: still there")
    }

    func testTodoEditPersists() {
        let app = openJordan()
        choose(app, todo(app), "TodoEdit")
        let f = app.alerts.textFields.firstMatch; XCTAssertTrue(f.waitForExistence(timeout: 5))
        f.tap(); f.typeText("cell ") // caret lands at the start of the alert field
        app.alerts.buttons["Save"].tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "cell ")).firstMatch.waitForExistence(timeout: 5), app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: " | "))
        app.buttons["Back"].firstMatch.tap(); XCTAssertTrue(scrollTo(app, "Jordan Lee").isHittable); scrollTo(app, "Jordan Lee").tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "cell ")).firstMatch.waitForExistence(timeout: 10), "still edited after reopening the profile")
    }

    // MARK: moment

    func testMomentDeleteThenUndo() {
        let app = openJordan()
        choose(app, moment(app), "MomentDelete", shot: "m3-moment-menu")
        XCTAssertTrue(moment(app).waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["UndoButton"].waitForExistence(timeout: 5)); app.buttons["UndoButton"].tap()
        XCTAssertTrue(moment(app).waitForExistence(timeout: 5))
    }

    func testMomentDeleteThenKillKeepsMoment() {
        let app = openJordan(disk: true)
        choose(app, moment(app), "MomentDelete")
        XCTAssertTrue(moment(app).waitForNonExistence(timeout: 5))
        app.terminate()
        XCTAssertTrue(moment(openJordan(disk: true)).waitForExistence(timeout: 10), "killed before the toast ended: still there")
    }

    func testFirstMeetingHasNoDelete() {
        let app = openJordan()
        let first = moment(app, "Met at Climate Demo Day")
        reveal(app, first)
        XCTAssertTrue(first.waitForExistence(timeout: 10)); first.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["MomentEdit"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["MomentDelete"].exists)
    }

    func testMomentEditPersists() {
        let app = openJordan()
        choose(app, moment(app), "MomentEdit")
        let title = app.textFields["MomentTitleField"]; XCTAssertTrue(title.waitForExistence(timeout: 5))
        clearAndType(title, "Coffee near Bryant Park")
        let note = app.textFields["MomentNoteField"].exists ? app.textFields["MomentNoteField"] : app.textViews["MomentNoteField"]
        note.tap(); note.typeText(" plus a walk")
        shot(app, "m3-moment-edit") // keyboard up: title, note and Save must stay visible
        XCTAssertTrue(app.buttons["MomentEditSave"].isHittable)
        app.buttons["MomentEditSave"].tap()
        XCTAssertTrue(moment(app, "Coffee near Bryant Park").waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap(); XCTAssertTrue(scrollTo(app, "Jordan Lee").isHittable); scrollTo(app, "Jordan Lee").tap()
        XCTAssertTrue(moment(app, "Coffee near Bryant Park").waitForExistence(timeout: 10), "still edited after reopening the profile")
    }
}
