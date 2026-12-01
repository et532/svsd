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
        // status bar, then the strip under the ask bar and beside it
        for (x, y) in [(200, 56), (200, 66), (200, 75), (200, 85), (6, 80)] as [(CGFloat, CGFloat)] {
            tap(x, y); XCTAssertFalse(back.waitForExistence(timeout: 1.5), "top \(x),\(y) opened a profile")
        }
        for (x, y) in [(200, bar.midY + 4), (8, bar.midY + 12), (200, bar.maxY + 4), (200, window.maxY - 10), (window.maxX - 5, bar.midY + 4)] {
            if x == 200, y < bar.maxY { continue } // that is the ask bar itself
            tap(x, y); XCTAssertFalse(back.waitForExistence(timeout: 1.5), "bottom \(x),\(y) opened a profile")
        }
        // a row in plain sight still opens
        tap(window.midX, window.midY)
        XCTAssertTrue(back.waitForExistence(timeout: 5), "a visible row no longer opens")
    }
}
