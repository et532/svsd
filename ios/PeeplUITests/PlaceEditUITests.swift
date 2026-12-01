import XCTest

/// The profile's Where tiles open a one-field edit sheet.
final class PlaceEditUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func shot(_ app: XCUIApplication, _ name: String) {
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png")) }
    }

    /// Replaces the sheet's text (tapping a field puts the caret at the end).
    func retype(_ field: XCUIElement, _ text: String) {
        field.tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: ((field.value as? String) ?? "").count + 2) + text)
    }

    func testEditPlace() {
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES", "-PeeplAPIBase", "http://127.0.0.1:9"]
        app.launch()
        XCTAssertTrue(app.buttons["Connections"].waitForExistence(timeout: 30)); app.buttons["Connections"].tap()
        let row = EditPersonUITests().scrollTo(app, "Jordan Lee"); XCTAssertTrue(row.isHittable, "Jordan Lee is in the list"); row.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 20))
        let from = app.buttons["Where-From"], met = app.buttons["Where-Met"], lives = app.buttons["Where-Lives"]
        for _ in 0..<4 where !(from.exists && from.frame.midY < app.frame.height - 200) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(from.waitForExistence(timeout: 10))
        let (fromBefore, metBefore, livesBefore) = (from.label, met.label, lives.label)
        shot(app, "p2-where")

        let field = app.textFields["PlaceField"]
        from.tap(); XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertTrue(fromBefore.hasSuffix(field.value as? String ?? "?"), "prefilled with the current value")
        retype(field, "Austin")
        shot(app, "p2-place-sheet")
        app.buttons["PlaceEditSave"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertEqual(from.label, "From, Austin")
        XCTAssertEqual(met.label, metBefore); XCTAssertEqual(lives.label, livesBefore)

        from.tap(); XCTAssertTrue(field.waitForExistence(timeout: 5))
        retype(field, "Nowhere")
        app.buttons["PlaceEditCancel"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertEqual(from.label, "From, Austin", "Cancel changes nothing")

        // a blank meeting place is stored as the "Somewhere" placeholder: the tile says Unknown, the sheet shows it blank
        met.tap(); XCTAssertTrue(field.waitForExistence(timeout: 5))
        retype(field, "")
        app.buttons["PlaceEditSave"].tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))
        XCTAssertEqual(met.label, "Met, Unknown")
        met.tap(); XCTAssertTrue(field.waitForExistence(timeout: 5))
        XCTAssertEqual(field.value as? String, field.placeholderValue, "Somewhere shows blank")
        app.buttons["PlaceEditCancel"].tap()
        XCTAssertEqual(from.label, "From, Austin"); XCTAssertEqual(lives.label, livesBefore)
    }
}
