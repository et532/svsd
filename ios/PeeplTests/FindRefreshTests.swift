import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class FindRefreshTests: XCTestCase {
    func testEditRefreshesCardsWithoutAskingAgain() throws {
        let ctx = ModelContext(try makeContainer())
        let note = "Met Sam Rivera at a pickleball meetup, designer at Kiln"
        let p = PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
        let ans = PeopleAnswer(title: "1 person", matches: [Match(person: PersonInfo(p), why: "plays pickleball")])
        let calls = AIClient.rankCalls
        p.name = "Sam Rivers"; p.profession = "Founder"
        let r = ans.refreshed([PersonInfo(p)])
        XCTAssertEqual(r.matches[0].person.name, "Sam Rivers")
        XCTAssertEqual(r.matches[0].person.profession, "Founder")
        XCTAssertEqual(r.matches[0].why, "plays pickleball")
        XCTAssertEqual(AIClient.rankCalls, calls, "no new rank request")
    }
}
