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
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sam Rivera'")).firstMatch.waitForExistence(timeout: 30))
        field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10)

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

/// M4: Remind me row and Dates section on the profile. Tests with `disk` use the real store (empty at first, the test adds
/// its own person) so a relaunch really reads what was saved; each uses its own name so they never meet the same person.
final class M4ProfileUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func shot(_ app: XCUIApplication, _ name: String) {
        if let dir = ProcessInfo.processInfo.environment["PEEPL_SHOT_DIR"] { try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png")) }
    }

    func launch(disk: Bool, open name: String? = nil) -> XCUIApplication {
        let app = XCUIApplication()
        // the disk store is shared with other suites (it may hold the sample people), so a relaunch opens by name through Find
        app.launchArguments = (disk ? [] : ["-PeeplInMemory", "YES", "-PeeplNoSeed", "YES"]) + (name.map { ["-findQuery", "open \($0)"] } ?? [])
            + ["-PeeplSkipOnboarding", "YES", "-PeeplToastSeconds", disk ? "120" : "8", "-PeeplAPIBase", "http://127.0.0.1:9", "-peepl.nameFixes.v1", "{}"]
        app.launch()
        return app
    }

    /// First launch: adds `name` and opens their profile. Later launches (`again`): opens them through Find.
    func profile(_ name: String, disk: Bool, again: Bool = false) -> XCUIApplication {
        let app = launch(disk: disk, open: again ? name : nil)
        if !again {
            // "Add someone" is the empty screen's button; once the store has people it is the ask bar's "Add person"
            let empty = app.buttons["Add someone"], bar = app.buttons["Add person"]
            XCTAssertTrue(empty.waitForExistence(timeout: 10) || bar.waitForExistence(timeout: 20))
            (empty.exists ? empty : bar).tap()
            let field = app.textFields.matching(identifier: "composer").firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 20))
            field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10); sleep(1)
            field.typeText("Just met \(name), a founder at Acme, at a meetup.")
            app.buttons["Send"].tap()
            let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            XCTAssertTrue(card.waitForExistence(timeout: 30)); sleep(2); card.staticTexts.firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 30))
        return app
    }

    /// Swipes up until `el` is on screen above the bottom bar.
    func reveal(_ app: XCUIApplication, _ el: XCUIElement) {
        for _ in 0..<8 where !(el.exists && el.isHittable && el.frame.midY < app.frame.height - 200) { app.swipeUp() }
        XCTAssertTrue(el.exists && el.isHittable, app.debugDescription)
    }

    func setRemind(_ app: XCUIApplication, _ item: String, shot name: String? = nil) {
        let row = app.buttons["RemindMe"]; reveal(app, row); row.tap()
        XCTAssertTrue(app.buttons["Remind-\(item)"].waitForExistence(timeout: 10))
        if let name { shot(app, name) }
        app.buttons["Remind-\(item)"].tap()
    }

    func addDate(_ app: XCUIApplication, label: String, month: String, shotName: String? = nil) {
        let add = app.buttons["AddDate"]; reveal(app, add); add.tap()
        let field = app.textFields["KeyDateLabel"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 12) + label)
        XCTAssertTrue(app.buttons["KeyDateSave"].isHittable, "Save is not covered by the keyboard")
        XCTAssertTrue(app.buttons["KeyDateMonth"].isHittable, "the date pickers are not covered by the keyboard")
        if let shotName { shot(app, shotName) }
        app.buttons["KeyDateMonth"].tap()
        app.buttons[month].tap()
        app.buttons["KeyDateSave"].tap()
        XCTAssertTrue(app.buttons["KeyDateRow-\(label)"].waitForExistence(timeout: 10), app.debugDescription)
    }

    func dateRow(_ app: XCUIApplication, _ label: String) -> XCUIElement { app.buttons["KeyDateRow-\(label)"] }

    func testRemindMePersistsAcrossRelaunch() {
        let name = "Remy Okafor"
        var app = profile(name, disk: true)
        setRemind(app, "Never", shot: "m4-remind-me")
        XCTAssertEqual(app.buttons["RemindMe"].value as? String, "Never")
        app.terminate()
        app = profile(name, disk: true, again: true)
        reveal(app, app.buttons["RemindMe"])
        XCTAssertEqual(app.buttons["RemindMe"].value as? String, "Never")
        setRemind(app, "Every 3 months")
        app.terminate()
        app = profile(name, disk: true, again: true)
        reveal(app, app.buttons["RemindMe"])
        XCTAssertEqual(app.buttons["RemindMe"].value as? String, "Every 3 months")
    }

    func testDateAddedStaysAfterRelaunch() {
        let name = "Dara Quill"
        var app = profile(name, disk: true)
        addDate(app, label: "Wedding day", month: "March", shotName: "m4-add-date")
        shot(app, "m4-dates-section")
        app.terminate()
        app = profile(name, disk: true, again: true)
        reveal(app, dateRow(app, "Wedding day"))
        XCTAssertTrue(dateRow(app, "Wedding day").label.contains("Mar 1"), dateRow(app, "Wedding day").label)
    }

    func testDateDeleteThenUndo() {
        let app = profile("Wen Castillo", disk: false)
        addDate(app, label: "Birthday", month: "May")
        let row = dateRow(app, "Birthday")
        row.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["KeyDateDelete"].waitForExistence(timeout: 10)); app.buttons["KeyDateDelete"].tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
        XCTAssertTrue(app.buttons["UndoButton"].waitForExistence(timeout: 5)); app.buttons["UndoButton"].tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
    }

    func testDateDeleteThenKillKeepsDate() {
        let name = "Kit Brandt"
        var app = profile(name, disk: true)
        addDate(app, label: "Birthday", month: "May")
        dateRow(app, "Birthday").press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["KeyDateDelete"].waitForExistence(timeout: 10)); app.buttons["KeyDateDelete"].tap()
        XCTAssertTrue(dateRow(app, "Birthday").waitForNonExistence(timeout: 5))
        app.terminate()
        app = profile(name, disk: true, again: true)
        reveal(app, dateRow(app, "Birthday"))
    }

    /// A date for today shows under Coming up on Connections; tapping it opens the profile.
    func testComingUpOnConnections() {
        let name = "Ida Flores"
        let app = profile(name, disk: false)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "LLLL"
        addDate(app, label: "Birthday", month: f.string(from: Date()))
        // addDate leaves day 1; set today's day
        dateRow(app, "Birthday").tap()
        let day = app.buttons["KeyDateDay"]; XCTAssertTrue(day.waitForExistence(timeout: 10)); day.tap()
        let today = app.buttons[String(Calendar.current.component(.day, from: Date()))]
        for _ in 0..<6 where !today.exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.45)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.2))) } // the menu lists days from 1; scroll to today's
        today.tap()
        app.buttons["KeyDateSave"].tap()
        XCTAssertTrue(dateRow(app, "Birthday").waitForExistence(timeout: 10))
        app.buttons["Back"].firstMatch.tap()
        let row = app.buttons["ComingUp-Birthday"]
        XCTAssertTrue(row.waitForExistence(timeout: 15), app.debugDescription)
        XCTAssertTrue(row.label.contains("today"), row.label)
        shot(app, "m4-coming-up")
        row.tap()
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 15))
    }

    /// The profile's own "Add a moment" composer dates a "yesterday" note yesterday.
    func testYesterdayMomentFromProfileComposer() {
        let app = profile("Nia Laurent", disk: false)
        let all = app.textFields.matching(identifier: "composer")
        let field = all.element(boundBy: all.count - 1)
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10); sleep(1)
        field.typeText("Had lunch with Nia yesterday.")
        app.buttons["Send"].tap()
        XCTAssertTrue(app.staticTexts["New moment saved for yesterday"].waitForExistence(timeout: 30))
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "MMM d"
        let day = f.string(from: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
        XCTAssertTrue(app.staticTexts[day].waitForExistence(timeout: 10), "the new moment is dated yesterday")
    }
}
