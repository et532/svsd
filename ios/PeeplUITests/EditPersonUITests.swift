import XCTest

/// M3 profile menu: Edit updates the profile, list and mindmap. (Written, not yet run: waiting for the UI slot.)
final class EditPersonUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func shot(_ app: XCUIApplication, _ name: String) {
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png")) }
    }

    /// Scrolls the lazy A-Z Connections list until the row for `name` is on screen (fast swipes, back a little when passed).
    func scrollTo(_ app: XCUIApplication, _ name: String) -> XCUIElement {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS ', ' AND NOT label CONTAINS 'Reach out'"))
        // hittable is not enough: a row peeking out under the ask bar is hittable only on the strip below the bar, at the screen's
        // bottom edge, and a tap there never reaches it (seen in ItemActionsUITests: tap at y 873 of 874, the profile never opened)
        func clear() -> Bool { row.isHittable && row.frame.midY > 150 && row.frame.midY < app.frame.height - 140 }
        for _ in 0..<40 {
            var last = row.exists ? row.frame : .zero // let a swipe stop coasting
            for _ in 0..<20 { Thread.sleep(forTimeInterval: 0.4); let f = row.exists ? row.frame : .zero; if f == last { break }; last = f }
            if clear() { break }
            if row.isHittable { // on screen but under the bar or the top controls: drag it to the middle, held at the end so it doesn't coast
                let mid = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                mid.press(forDuration: 0.05, thenDragTo: mid.withOffset(CGVector(dx: 0, dy: app.frame.midY - row.frame.midY)), withVelocity: .slow, thenHoldForDuration: 0.3)
            } else if let first = rows.allElementsBoundByIndex.first?.label, first > name { app.swipeDown() } else { app.swipeUp(velocity: .fast) }
        }
        return row
    }

    func testEditPerson() {
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES", "-PeeplAPIBase", "http://127.0.0.1:9"]
        app.launch()
        XCTAssertTrue(app.buttons["Connections"].waitForExistence(timeout: 30)); app.buttons["Connections"].tap()
        let start = scrollTo(app, "Jordan Lee"); XCTAssertTrue(start.isHittable, "Jordan Lee is in the list"); start.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 10))
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["EditPerson"].waitForExistence(timeout: 5))
        shot(app, "m3-profile-menu")
        app.buttons["EditPerson"].tap()
        let name = app.textFields["EditName"]; XCTAssertTrue(name.waitForExistence(timeout: 5))
        // Cancel with changes asks first
        name.tap(); name.typeText("x")
        shot(app, "m3-edit-person") // keyboard up, Save visible
        app.buttons["EditCancel"].tap()
        XCTAssertTrue(app.buttons["Discard changes"].waitForExistence(timeout: 5), app.debugDescription)
        // iOS 26 shows no Keep editing button on an iPhone sheet; the cancel action is tapping outside it
        if app.buttons["Keep editing"].exists { app.buttons["Keep editing"].tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.45)).tap() }
        XCTAssertFalse(app.buttons["Discard changes"].waitForExistence(timeout: 2))
        name.tap() // caret goes to the end; delete the whole current value, then type the new name
        name.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: ((name.value as? String) ?? "").count + 2))
        name.typeText("Jordan Leigh")
        XCTAssertEqual(name.value as? String, "Jordan Leigh")
        app.buttons["EditSave"].tap()
        XCTAssertTrue(app.staticTexts["Jordan Leigh"].firstMatch.waitForExistence(timeout: 10), "the profile shows the new name")
        // the new name shows in the Connections list and on the mindmap (its name pill)
        XCTAssertTrue(app.buttons["Back"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap() // straight back to the list
        let row = scrollTo(app, "Jordan Leigh")
        XCTAssertTrue(row.isHittable, "the list shows the new name")
        row.tap()
        XCTAssertTrue(app.buttons["View connections"].waitForExistence(timeout: 10)); app.buttons["View connections"].tap()
        XCTAssertTrue(app.buttons["View Jordan Leigh"].waitForExistence(timeout: 10), "the mindmap shows the new name")
        app.buttons["View Jordan Leigh"].tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 10))
        app.buttons["More"].tap(); app.buttons["DeletePerson"].tap()
        XCTAssertTrue(app.sheets.buttons["Delete person"].waitForExistence(timeout: 5))
        shot(app, "m3-delete-confirm")
    }
}
