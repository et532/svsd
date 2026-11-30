import XCTest
@testable import Peepl

@MainActor
final class NavTests: XCTestCase {
    func testDoubleTapDoesNotStackTheSameScreenTwice() {
        let nav = Nav()
        nav.push(.profile("abby-lin-chen")); nav.push(.profile("abby-lin-chen"))
        XCTAssertEqual(nav.layers, [.profile("abby-lin-chen")])
    }

    private func person(_ id: String) -> Person {
        let nowhere = Place(city: "Unknown", lat: 0, lng: 0)
        return Person(id: id, name: "Pat Lowe", context: "social", alsoContext: nil, profession: "", story: "", tags: [],
                      from: nowhere, met: nowhere, livesNow: nowhere, lifeStage: nil, lastContacted: "2026-01-01", knows: [], mutualNotes: [:], closeness: nil)
    }

    func testBackPillReopensTheProfileAtItsScrollOnce() {
        for y: CGFloat in [0, 580] { // at the top, and part-way down
            let nav = Nav()
            nav.push(.profile("a")); nav.viewConnections(person("a"), scroll: y)
            XCTAssertEqual(nav.layers, []); XCTAssertEqual(nav.focus?.scroll, y)
            XCTAssertNil(nav.takeScroll("a"), "nothing to restore until the pill is tapped")
            nav.backToFocus()
            XCTAssertEqual(nav.layers, [.profile("a")]); XCTAssertNil(nav.focus)
            XCTAssertNil(nav.takeScroll("b"), "only the profile the pill names")
            XCTAssertEqual(nav.takeScroll("a"), y)
            XCTAssertNil(nav.takeScroll("a"), "once")
        }
    }

    func testOtherWaysInOpenAtTheTop() {
        let nav = Nav()
        nav.viewConnections(person("a"), scroll: 580)
        nav.open("a", from: .zero) // list row / mindmap name pill / mutual
        XCTAssertNil(nav.takeScroll("a"))
        nav.layers = []; nav.backToFocus(); nav.pop(); nav.push(.profile("a")) // an offset nobody took does not outlive the next push
        XCTAssertNil(nav.takeScroll("a"))
    }

    func testDeletedPersonIsForgottenWithTheirScroll() {
        let nav = Nav()
        nav.viewConnections(person("a"), scroll: 580)
        nav.forget("b"); XCTAssertEqual(nav.focus?.scroll, 580)
        nav.forget("a"); XCTAssertNil(nav.focus)
        nav.backToFocus(); XCTAssertEqual(nav.layers, [])
        nav.viewConnections(person("a"), scroll: 580); nav.backToFocus(); nav.forget("a")
        XCTAssertNil(nav.takeScroll("a"))
    }

    func testBannerEdgeFollowsTheScrollUntilItIsTheBar() {
        var pin = HeroPin(height: 228, top: 62, scrolled: -40) // travel 228 - 62 - 56 - 18 = 92
        XCTAssertEqual(pin.lift, 0)
        pin.scrolled = 46; XCTAssertEqual(pin.progress, 0.5)
        pin.scrolled = 500; XCTAssertEqual(pin.lift, 92); XCTAssertEqual(pin.progress, 1)
        pin.height = 0; XCTAssertEqual(pin.progress, 0) // not measured yet
    }

    func testSameProfileFurtherDownIsAllowed() { // A -> B -> A is a normal trail of mutuals
        let nav = Nav()
        nav.push(.profile("a")); nav.push(.profile("b")); nav.push(.profile("a"))
        XCTAssertEqual(nav.layers.count, 3)
    }

    func testReopenedScreenGetsAFreshKey() { // a reused key kept a swiped-away profile's off-screen offset
        let nav = Nav()
        nav.push(.profile("a")); let first = nav.keys
        nav.pop(); nav.push(.profile("a"))
        XCTAssertEqual(nav.keys.count, 1)
        XCTAssertNotEqual(nav.keys, first)
        nav.layers = []; XCTAssertEqual(nav.keys, [])
    }
}
