import XCTest

/// The list fades out at both ends; where nothing shows, a tap must not open anyone.
final class ConnectionsEdgeUITests: XCTestCase {
    func testHiddenRowsTakeNoTaps() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Add person"].waitForExistence(timeout: 20))
        sleep(2)
        app.swipeUp(); sleep(2) // rows now lie under both ends
        let window = app.windows.firstMatch.frame
        func tap(_ x: CGFloat, _ y: CGFloat) {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y)).tap()
        }
        let back = app.buttons["Back"], bar = app.buttons["Add person"].frame
        // status bar, then the strip under the ask bar
        for (x, y) in [(200, 56), (200, 66), (200, 75), (200, 85), (6, 80)] as [(CGFloat, CGFloat)] {
            tap(x, y); XCTAssertFalse(back.waitForExistence(timeout: 1.5), "top \(x),\(y) opened a profile")
        }
        // the strip under the ask bar is within its touch slop, so Find / Add may open there, but never a row's profile
        let below = (bar.maxY + window.maxY) / 2
        for (x, y) in [(200, below), (200, window.maxY - 4), (8, below), (window.maxX - 5, below)] {
            tap(x, y); XCTAssertFalse(app.buttons["More"].waitForExistence(timeout: 1.5), "bottom \(x),\(y) opened a profile")
            if back.exists { back.tap(); sleep(2) }
        }
        // a row in plain sight still opens
        tap(window.midX, window.midY)
        XCTAssertTrue(app.buttons["More"].waitForExistence(timeout: 5), "a visible row no longer opens") // "Back" is also Add / Find's X
    }

    /// The controls drawn over the list's faded ends still get their own taps, not the row underneath.
    func testControlsOverRowsTakeTheirOwnTaps() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-PeeplInMemory", "YES", "-PeeplSkipOnboarding", "YES"]
        app.launch()
        XCTAssertTrue(app.buttons["Add person"].waitForExistence(timeout: 20))
        sleep(2)
        app.swipeUp(); sleep(2) // rows now lie under both ends
        let profile = app.buttons["More"], close = app.buttons["Close"]
        // each by its own heading: the close button is the same on both
        for (name, heading) in [("Add person", "Tell me about a new person or moment"), ("Ask me about people", "Search for someone by…")] {
            app.buttons[name].tap()
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 5), "\(name) did not open its screen")
            XCTAssertFalse(profile.exists, "\(name) opened the row underneath")
            close.tap(); sleep(2)
        }
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Back up"].waitForExistence(timeout: 5), "Settings did not open")
        XCTAssertFalse(profile.exists, "Settings opened the row underneath")
    }
}
