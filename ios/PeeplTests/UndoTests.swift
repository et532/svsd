import XCTest
@testable import Peepl

@MainActor final class UndoTests: XCTestCase {
    final class Log { var e: [String] = [] }
    private func run(_ nav: Nav, _ log: Log, _ name: String = "a") {
        nav.deleteWithUndo(label: "\(name) deleted", hide: { log.e.append("hide\(name)") }, commit: { log.e.append("commit\(name)") }, restore: { log.e.append("restore\(name)") })
    }

    func testUndoRestoresAndNeverCommits() {
        let nav = Nav(), log = Log()
        run(nav, log); nav.undo?(); nav.commitPending()
        XCTAssertEqual(log.e, ["hidea", "restorea"])
        XCTAssertNil(nav.toast)
    }
    func testExpiryCommits() async throws {
        let nav = Nav(), log = Log(); nav.toastDuration = .milliseconds(50)
        run(nav, log)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(log.e, ["hidea", "commita"]); XCTAssertNil(nav.toast); XCTAssertNil(nav.undo)
    }
    func testBackgroundCommits() {
        let nav = Nav(), log = Log()
        run(nav, log); nav.commitPending(); nav.commitPending()
        XCTAssertEqual(log.e, ["hidea", "commita"])
    }
    func testAnotherDeleteCommitsFirst() {
        let nav = Nav(), log = Log()
        run(nav, log, "a"); run(nav, log, "b")
        XCTAssertEqual(log.e, ["hidea", "commita", "hideb"])
        nav.undo?()
        XCTAssertEqual(log.e.last, "restoreb"); XCTAssertFalse(log.e.contains("commitb"))
    }
}
