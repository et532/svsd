import XCTest

/// MVP-1 flows nobody had tapped through: the OpenAI consent sheet in Settings and the losing-touch nudge.
/// Same launch setup as M5FlowUITests: a throwaway store with the 201 sample people and an AI address nothing listens on.
/// Find's "Draft a message" (bubble, Copy Text, Share) is already driven by M5FlowUITests.testFindClimbingDraft.
final class MVPFlowUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES", "-PeeplAPIBase", "http://127.0.0.1:9", "-peepl.nameFixes.v1", "{}"] + extra
        app.launch()
        return app
    }

    func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func has(_ app: XCUIApplication, _ text: String, timeout: TimeInterval = 20) -> Bool {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.waitForExistence(timeout: timeout)
    }

    /// A List toggle spans its whole row; tap the switch itself, at the right end.
    func flip(_ toggle: XCUIElement) { toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap() }

    // MARK: Settings: OpenAI switch asks for consent first

    func testOpenAISwitchAsksForConsent() {
        let app = launch(["-PeeplResetAI", "YES"]) // no consent and the switch off, whatever an earlier run left
        if app.buttons["Connections"].waitForExistence(timeout: 20) { app.buttons["Connections"].tap() }
        let settings = app.buttons["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 20))
        settings.tap()

        let toggle = app.switches["Use OpenAI"]
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 10), "Settings is open")
        // the sheet opens at medium height and its list is lazy: the switch doesn't exist until scrolled to
        for _ in 0..<4 where !(toggle.exists && toggle.isHittable) { app.swipeUp() }
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0", "off by default")

        // On -> the consent sheet; Not now leaves it off
        flip(toggle)
        XCTAssertTrue(app.staticTexts["Use OpenAI?"].waitForExistence(timeout: 10), "consent sheet")
        shot("MVP-consent")
        app.buttons["Not now, keep OpenAI off"].tap()
        XCTAssertTrue(app.staticTexts["Use OpenAI?"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "0", "Not now keeps it off")

        // On again -> the sheet again; Agree turns it on
        flip(toggle)
        XCTAssertTrue(app.staticTexts["Use OpenAI?"].waitForExistence(timeout: 10), "asked again, nothing was agreed")
        app.buttons["Agree and turn on OpenAI"].tap()
        XCTAssertTrue(app.staticTexts["Use OpenAI?"].waitForNonExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "1", "Agree turns it on")
        shot("MVP-openai-on")

        // Leave it off, so later UI tests in the same simulator don't run with OpenAI on
        flip(toggle)
        XCTAssertEqual(toggle.value as? String, "0")
        XCTAssertFalse(app.staticTexts["Use OpenAI?"].exists, "turning off needs no consent")
    }

    // MARK: Connections: losing-touch nudge

    /// A meeting in the current year is stored as today but reads as the year, so it can still be marked; the tap must redraw
    /// the profile although `lastContacted` does not change.
    func testMarkTalkedTodayOverACurrentYearMeeting() {
        let app = launch(["-PeeplNoSeed", "YES"])
        XCTAssertTrue(app.buttons["Add someone"].waitForExistence(timeout: 20))
        app.buttons["Add someone"].tap()
        let year = Calendar.current.component(.year, from: Date())
        let field = app.textFields.matching(identifier: "composer").firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 20))
        field.tap(); _ = app.keyboards.firstMatch.waitForExistence(timeout: 10); sleep(1)
        field.typeText("Met Rae Okonjo in \(year) at a book club")
        app.buttons["Send"].tap()
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Rae Okonjo'")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 30)); sleep(2); card.staticTexts.firstMatch.tap() // the keyboard is still sliding away and the card moves with it

        XCTAssertTrue(app.staticTexts["Last talked: \(year)"].waitForExistence(timeout: 20), "the year, not an invented day")
        let mark = app.buttons["Mark talked today"]
        XCTAssertTrue(mark.waitForExistence(timeout: 10))
        shot("MVP-talked-year")
        mark.tap()
        XCTAssertTrue(app.staticTexts["Last talked: Today"].waitForExistence(timeout: 10))
        XCTAssertTrue(mark.waitForNonExistence(timeout: 10), "hidden once the line reads Today")
        shot("MVP-talked-year-marked")
    }

    /// Jordan Smith is always among the sample people (Diverse.keep) and was last in touch 2023-01-15 (closeness 1, 120 days),
    /// so he is due: his row carries the Reach out dot (the separate Reach out section was removed 2026-12-02).
    func testReachOutAndTalkedToday() {
        let app = launch(["-peepl.nudgeSnooze", "{}"]) // no snoozes from earlier runs
        if app.buttons["Connections"].waitForExistence(timeout: 20) { app.buttons["Connections"].tap() }
        let due = NSPredicate(format: "label BEGINSWITH 'Jordan Smith' AND label CONTAINS 'Reach out'")
        let row = app.buttons.matching(due).firstMatch
        for _ in 0..<12 where !row.waitForExistence(timeout: 2) { app.swipeUp() } // A-Z list: he is not at the top
        XCTAssertTrue(row.exists, "Jordan Smith is due, with the dot")
        shot("MVP-reach-out")
        row.tap()

        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 20), "his profile")
        XCTAssertTrue(has(app, "Haven't talked in"), "the losing-touch card")
        app.buttons["Mark talked today"].tap()
        XCTAssertTrue(has(app, "Marked as talked today"))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Haven't talked in")).firstMatch.waitForNonExistence(timeout: 10), "card gone")
        XCTAssertTrue(app.staticTexts["Last talked: Today"].waitForExistence(timeout: 10), "the line takes the card's place")
        XCTAssertTrue(app.buttons["Mark talked today"].waitForNonExistence(timeout: 10), "hidden once it is today")
        shot("MVP-talked-today")

        app.buttons["Back"].tap()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 20), "back on Connections")
        XCTAssertTrue(app.buttons.matching(due).firstMatch.waitForNonExistence(timeout: 10), "no longer due")
    }
}
