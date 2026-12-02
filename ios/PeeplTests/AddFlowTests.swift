import XCTest
import SwiftData
@testable import Peepl

final class AddFlowTests: XCTestCase {
    private struct P: Named { let id: String; let name: String }
    private let people = [P(id: "p", name: "Priya Menon"), P(id: "s", name: "Jordan Smith"), P(id: "l", name: "Jordan Lee")]

    func testTwoJordansAsk() {
        guard case .choose(let c) = AddPath.decide("Caught up with Jordan over lunch.", people: people) else { return XCTFail() }
        XCTAssertEqual(c.map(\.name), ["Jordan Smith", "Jordan Lee"])
    }
    func testOneMatchSavesMoment() {
        guard case .moment(let p) = AddPath.decide("Caught up with Priya over lunch.", people: people) else { return XCTFail() }
        XCTAssertEqual(p.id, "p")
    }
    func testNewPerson() {
        guard case .newPerson = AddPath.decide("Met Sam Rivera at a pickleball meetup", people: people) else { return XCTFail() }
    }

    func testListWording() {
        XCTAssertEqual(AddMany.list(["Maya", "Theo"]), "Maya and Theo")
        XCTAssertEqual(AddMany.list(["A", "B", "C"]), "A, B and C")
    }
    @MainActor func testTwoPersonNoteCreatesLinkedPeople() async throws {
        let ctx = ModelContext(try makeContainer())
        let notes = Capture.splitPeople("Dinner with Maya Chen and Theo Park. Maya is a designer at Kiln. Met at dinner.")
        XCTAssertEqual(notes.count, 2)
        let made = await AddMany.create(notes, people: [], in: ctx).made
        XCTAssertEqual(made.count, 2)
        XCTAssertTrue(made[0].knows.contains(made[1].id) && made[1].knows.contains(made[0].id))
    }
    func testPartnerName() {
        XCTAssertEqual(Capture.partnerName("Met Austin Liu at climbing. His girlfriend named Christina came too."), "Christina")
        XCTAssertEqual(Capture.partnerName("Met Sam, his wife Dana Cole is a nurse"), "Dana Cole")
        XCTAssertNil(Capture.partnerName("Met Sam, a partner at Kiln"))
        XCTAssertNil(Capture.partnerName("Met Sam at a bar"))
    }
    @MainActor func testPartnerRowShowsNoFakePlace() async throws {
        let ctx = ModelContext(try makeContainer())
        let note = "Met Austin Liu at the climbing gym. He is a designer, girlfriend named Christina."
        let austin = PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
        let c = try XCTUnwrap(PeopleStore.createPartner(of: austin, note: note, in: ctx))
        XCTAssertEqual(c.met.context, "Somewhere"); XCTAssertFalse(c.subtitle.contains("Somewhere")); XCTAssertEqual(c.subtitle, "")
    }
    @MainActor func testOnlyThePartnerIsMentionedOnly() async throws {
        let ctx = ModelContext(try makeContainer())
        let note = "Met Austin Liu at the climbing gym. He is a designer, girlfriend named Christina."
        let austin = PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
        let c = try XCTUnwrap(PeopleStore.createPartner(of: austin, note: note, in: ctx))
        XCTAssertTrue(c.isMentionedOnly); XCTAssertFalse(austin.isMentionedOnly)
    }
    @MainActor func testPartnerBecomesWeakMutual() async throws {
        let ctx = ModelContext(try makeContainer())
        let note = "Met Austin Liu at the climbing gym. He is a designer, girlfriend named Christina."
        let austin = PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
        XCTAssertEqual(austin.name, "Austin Liu")
        let christina = try XCTUnwrap(PeopleStore.createPartner(of: austin, note: note, in: ctx))
        XCTAssertEqual(christina.name, "Christina")
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 2)
        XCTAssertEqual(austin.knows, [christina.id]); XCTAssertEqual(christina.knows, [austin.id])
        XCTAssertEqual(austin.weakKnows, [christina.id]); XCTAssertEqual(christina.weakKnows, [austin.id])
        // someone you already have by that name is left alone
        XCTAssertNil(PeopleStore.createPartner(of: austin, note: note, in: ctx))
        // removing the link clears the flag
        PeopleStore.unlinkMutual(austin, christina, in: ctx)
        XCTAssertTrue(austin.weakKnows.isEmpty && christina.weakKnows.isEmpty)
    }
    @MainActor func testSeveralPersonNoteAddsToExistingProfile() async throws {
        let ctx = ModelContext(try makeContainer())
        let maya = PeopleStore.createPerson(Capture.parsePerson("Met Maya Chen at a run club", people: []), note: "Met Maya Chen at a run club", in: ctx)
        maya.lastContacted = "2026-01-05"
        let moments = maya.moments.count
        let notes = Capture.splitPeople("Dinner with Maya Chen and Theo Park. Maya is a designer at Kiln. Met at dinner.")
        let r = await AddMany.create(notes, people: [maya], in: ctx)
        XCTAssertEqual(r.merged, [maya.id])
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 2)
        XCTAssertEqual(maya.moments.count, moments + 1)
        XCTAssertEqual(maya.lastContacted, Capture.today())
        let theo = try XCTUnwrap(r.made.first { $0.id != maya.id })
        XCTAssertTrue(maya.knows.contains(theo.id) && theo.knows.contains(maya.id))
    }
}
