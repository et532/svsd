import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class MutualTests: XCTestCase {
    private func two(_ ctx: ModelContext) -> (Person, Person) {
        func make(_ id: String) -> Person {
            Person(id: id, name: id, context: "social", alsoContext: nil, profession: "", story: "", tags: [],
                   from: Place(city: "Unknown", lat: 0, lng: 0), met: Place(city: "Unknown", lat: 0, lng: 0), livesNow: Place(city: "Unknown", lat: 0, lng: 0),
                   lifeStage: nil, lastContacted: "2026-03-10", knows: [], mutualNotes: [:], closeness: nil)
        }
        let a = make("a"), b = make("b"); ctx.insert(a); ctx.insert(b); return (a, b)
    }

    func testLinkIsBothWays() throws {
        let ctx = ModelContext(try makeContainer()); let (a, b) = two(ctx)
        PeopleStore.linkMutual(a, b, in: ctx)
        XCTAssertEqual(a.knows, ["b"]); XCTAssertEqual(b.knows, ["a"])
    }

    func testUnlinkRemovesBothSidesAndNotes() throws {
        let ctx = ModelContext(try makeContainer()); let (a, b) = two(ctx)
        PeopleStore.linkMutual(a, b, in: ctx); a.mutualNotes["b"] = "x"; b.mutualNotes["a"] = "y"
        PeopleStore.unlinkMutual(a, b, in: ctx)
        XCTAssertTrue(a.knows.isEmpty); XCTAssertTrue(b.knows.isEmpty)
        XCTAssertNil(a.mutualNotes["b"]); XCTAssertNil(b.mutualNotes["a"])
    }

    func testUndoBeforeCommitLeavesLinkUntouched() throws {
        let ctx = ModelContext(try makeContainer()); let (a, b) = two(ctx)
        PeopleStore.linkMutual(a, b, in: ctx)
        let nav = Nav(); var hidden = false
        nav.deleteWithUndo(label: "Mutual removed", hide: { hidden = true }, commit: { PeopleStore.unlinkMutual(a, b, in: ctx) }, restore: { hidden = false })
        XCTAssertTrue(hidden); XCTAssertEqual(a.knows, ["b"], "hide() is view state only")
        nav.undo?(); XCTAssertFalse(hidden); XCTAssertEqual(a.knows, ["b"]); XCTAssertEqual(b.knows, ["a"])
    }
}
