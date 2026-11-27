import XCTest

/// M4: a moment logged with "yesterday" in it is dated yesterday, and the saved toast says so.
final class M4UITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func testYesterdayMomentFromAdd() {
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplNoSeed", "YES", "-PeeplSkipOnboarding", "YES", "-PeeplToastSeconds", "60", "-PeeplAPIBase", "http://127.0.0.1:9", "-peepl.nameFixes.v1", "{}"]
        app.launch()
        app.buttons["Add someone"].tap()
        let field = app.textFields.matching(identifier: "composer").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10); sleep(1)
        field.typeText("Just met Sam Rivera, a founder at Acme, at a meetup.")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.buttons["addAnother"].waitForExistence(timeout: 30))
        app.buttons["addAnother"].tap()

        field.typeText("Had coffee with Sam Rivera yesterday.")
        app.buttons["Send"].tap()
        let toast = app.staticTexts.matching(NSPredicate(format: "label == 'New moment saved for yesterday'")).firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 30), "the toast says it was for yesterday")
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/m4-dated-toast.png")) }

        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "MMM d"
        let day = f.string(from: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
        XCTAssertTrue(app.staticTexts[day].waitForExistence(timeout: 10), "the moment on the profile is dated yesterday")
    }
}
