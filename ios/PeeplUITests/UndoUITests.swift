import XCTest

/// Not run yet (UI slot). The Undo toast needs a delete wired to `Nav.deleteWithUndo` (later m3 tasks); until then this checks only that no Undo shows.
final class UndoUITests: XCTestCase {
    func testLaunchHasNoUndoButton() {
        let app = XCUIApplication(); app.launchArguments = ["-PeeplSkipOnboarding", "YES", "-PeeplInMemory", "YES"]; app.launch()
        XCTAssertFalse(app.buttons["UndoButton"].exists)
    }
}
