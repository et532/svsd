import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class ItemActionsTests: XCTestCase {
    private func person(_ ctx: ModelContext, last: String = "2026-03-10") -> (Person, Moment, Moment, Moment) {
        let p = Person(id: "p", name: "Pat", context: "social", alsoContext: nil, profession: "", story: "", tags: ["a", "b"],
                       from: Place(city: "Unknown", lat: 0, lng: 0), met: Place(city: "Unknown", lat: 0, lng: 0), livesNow: Place(city: "Unknown", lat: 0, lng: 0),
                       lifeStage: nil, lastContacted: last, knows: [], mutualNotes: [:], closeness: nil)
        let first = Moment(id: "m0", date: "2026-01-05", title: "First", firstMeeting: true)
        let mid = Moment(id: "m1", date: "2026-02-01", title: "Mid")
        let newest = Moment(id: "m2", date: "2026-03-10", title: "Newest")
        ctx.insert(p); p.moments = [first, mid, newest]
        return (p, first, mid, newest)
    }

    func testDeletingTheLatestMomentMovesLastContactBack() throws {
        let ctx = ModelContext(try makeContainer()); let (p, _, _, newest) = person(ctx)
        XCTAssertTrue(PeopleStore.deleteMoment(newest, of: p, in: ctx))
        XCTAssertEqual(p.lastContacted, "2026-02-01"); XCTAssertEqual(p.moments.count, 2); XCTAssertTrue(p.removedItemIds.contains("m2"))
    }
    func testDeletingAnOlderMomentKeepsLastContact() throws {
        let ctx = ModelContext(try makeContainer()); let (p, _, mid, _) = person(ctx)
        PeopleStore.deleteMoment(mid, of: p, in: ctx)
        XCTAssertEqual(p.lastContacted, "2026-03-10")
    }
    func testRedatingTheLatestMomentMovesLastContactBack() throws {
        let ctx = ModelContext(try makeContainer()); let (p, _, _, newest) = person(ctx)
        PeopleStore.editMoment(newest, of: p, title: "Newest", note: "", date: "2026-01-20", in: ctx)
        XCTAssertEqual(p.lastContacted, "2026-02-01")
    }
    func testFirstMeetingIsNotDeletable() throws {
        let ctx = ModelContext(try makeContainer()); let (p, first, _, _) = person(ctx)
        XCTAssertFalse(PeopleStore.canDelete(first))
        XCTAssertFalse(PeopleStore.deleteMoment(first, of: p, in: ctx))
        XCTAssertEqual(p.moments.count, 3)
    }
    func testEditingFirstMeetingDateClearsMetDateUnknown() throws {
        let ctx = ModelContext(try makeContainer()); let (p, first, _, _) = person(ctx)
        p.metDateUnknown = true
        PeopleStore.editMoment(first, of: p, title: "First", note: "", date: "2026-01-05", in: ctx)
        XCTAssertTrue(p.metDateUnknown, "same date: still unknown")
        PeopleStore.editMoment(first, of: p, title: "First", note: "", date: "2026-01-06", in: ctx)
        XCTAssertFalse(p.metDateUnknown)
    }
    func testEditingFirstMeetingDateClearsLifeStage() throws {
        let ctx = ModelContext(try makeContainer()); let (p, first, _, _) = person(ctx)
        p.lifeStage = "college"
        PeopleStore.editMoment(first, of: p, title: "First", note: "", date: first.date, in: ctx)
        XCTAssertEqual(p.lifeStage, "college")
        PeopleStore.editMoment(first, of: p, title: "First", note: "", date: "2026-02-02", in: ctx)
        XCTAssertNil(p.lifeStage)
    }
    func testEditsPersistOnDisk() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("items-\(UUID().uuidString).store")
        do {
            let ctx = ModelContext(try makeContainer(at: url)); let (p, _, mid, _) = person(ctx)
            let todo = Todo(id: "t1", text: "old"); p.todos.append(todo); try ctx.save()
            PeopleStore.editMoment(mid, of: p, title: "Renamed", note: "new note", date: "2026-02-02", in: ctx)
            PeopleStore.editTodo(todo, of: p, text: "new todo", in: ctx)
            PeopleStore.removeTag("a", from: p, in: ctx)
        }
        let ctx = ModelContext(try makeContainer(at: url))
        let p = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Person>()).first)
        let m = try XCTUnwrap(p.moments.first { $0.id == "m1" })
        XCTAssertEqual(m.title, "Renamed"); XCTAssertEqual(m.text, "new note"); XCTAssertEqual(m.date, "2026-02-02")
        XCTAssertEqual(p.todos.first?.text, "new todo"); XCTAssertEqual(p.tags, ["b"])
    }
    func testDeleteTodoRecordsId() throws {
        let ctx = ModelContext(try makeContainer()); let (p, _, _, _) = person(ctx)
        p.addTodo(id: "t9", text: "x"); PeopleStore.deleteTodo(p.todos[0], of: p, in: ctx)
        XCTAssertTrue(p.todos.isEmpty); XCTAssertEqual(p.removedItemIds, ["t9"])
    }
}
