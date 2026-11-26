import XCTest

/// M3 profile menu: Edit updates the profile, list and mindmap. (Written, not yet run: waiting for the UI slot.)
final class EditPersonUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func shot(_ app: XCUIApplication, _ name: String) {
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png")) }
    }

    func testEditPerson() {
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES", "-PeeplAPIBase", "http://127.0.0.1:9", "-findQuery", "open Jordan Lee"]
        app.launch()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 30))
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["EditPerson"].waitForExistence(timeout: 5))
        shot(app, "m3-profile-menu")
        app.buttons["EditPerson"].tap()
        let name = app.textFields["EditName"]; XCTAssertTrue(name.waitForExistence(timeout: 5))
        // Cancel with changes asks first
        name.tap(); name.typeText("x")
        shot(app, "m3-edit-person") // keyboard up, Save visible
        app.buttons["EditCancel"].tap()
        XCTAssertTrue(app.buttons["Keep editing"].waitForExistence(timeout: 5))
        app.buttons["Keep editing"].tap()
        name.press(forDuration: 1); if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        name.typeText("Jordan Leigh")
        app.buttons["EditSave"].tap()
        XCTAssertTrue(app.staticTexts["Jordan Leigh"].firstMatch.waitForExistence(timeout: 10), "the profile shows the new name")
        // the new name shows in the Connections list and on the mindmap (its name pill)
        app.buttons["Back"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Connections"].waitForExistence(timeout: 10)); app.buttons["Connections"].tap()
        let row = app.staticTexts["Jordan Leigh"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the list shows the new name")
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
