import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class NudgesTests: XCTestCase {
    let today = "2026-11-22"
    var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "nudges-test")!
        defaults.removePersistentDomain(forName: "nudges-test")
    }

    func ago(_ n: Int) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Calendar.current.date(byAdding: .day, value: -n, to: f.date(from: today)!)!)
    }

    func person(_ id: String = "a", closeness: Int?, days: Int, last: String? = nil) -> Person {
        Person(id: id, name: id, context: "x", alsoContext: nil, profession: "", story: "", tags: [],
               from: Capture.place(nil, fallback: "X"), met: Capture.place(nil, fallback: "X"),
               livesNow: Capture.place(nil, fallback: "X"), lifeStage: nil, lastContacted: last ?? ago(days),
               knows: [], mutualNotes: [:], closeness: closeness)
    }

    func isDue(_ c: Int?, _ days: Int) -> Bool {
        !Nudges.due([person(closeness: c, days: days)], today: today, snoozed: [:]).isEmpty
    }

    func testThresholds() {
        for (c, t) in [(3, 30), (2, 60), (1, 120), (nil, 120)] as [(Int?, Int)] {
            XCTAssertFalse(isDue(c, t - 1)); XCTAssertTrue(isDue(c, t)); XCTAssertTrue(isDue(c, t + 1))
        }
    }

    func testUnparseableNotDue() {
        XCTAssertTrue(Nudges.due([person(closeness: 3, days: 0, last: "soon")], today: today, snoozed: [:]).isEmpty)
    }

    func testMostOverdueFirst() {
        let list = [person("a", closeness: 3, days: 40), person("b", closeness: 3, days: 90)]
        XCTAssertEqual(Nudges.due(list, today: today, snoozed: [:]).map(\.id), ["b", "a"])
    }

    func testSnoozeHidesThenExpires() {
        let p = person(closeness: 3, days: 100)
        Nudges.snooze("a", today: today, defaults)
        let s = Nudges.load(defaults)
        XCTAssertEqual(s["a"], "2026-12-22")
        XCTAssertTrue(Nudges.due([p], today: "2026-12-22", snoozed: s).isEmpty)
        XCTAssertFalse(Nudges.due([p], today: "2026-12-23", snoozed: s).isEmpty)
        Nudges.clearSnooze("a", defaults)
        XCTAssertTrue(Nudges.load(defaults).isEmpty)
    }

    func testTalkedTodayAndAddMomentClearSnooze() throws {
        let ctx = ModelContext(try makeContainer())
        for id in ["t", "m"] {
            let p = person(id, closeness: 2, days: 400); ctx.insert(p)
            Nudges.snooze(id)
            XCTAssertNotNil(Nudges.load()[id])
            if id == "t" { PeopleStore.talkedToday(p, in: ctx) } else { PeopleStore.addMoment(to: p, note: "Coffee", in: ctx) }
            XCTAssertNil(Nudges.load()[id])
            XCTAssertEqual(p.lastContacted, Capture.today())
            XCTAssertTrue(Nudges.due([p], today: Capture.today(), snoozed: [:]).isEmpty)
            if id == "t" { XCTAssertEqual(p.closeness, 2) }
        }
    }

    func testRemindChoices() {
        for (every, t) in [(14, 14), (30, 30), (90, 90), (180, 180)] {
            let p = person(closeness: 3, days: 0); p.remindEveryDays = every
            p.lastContacted = ago(t - 1); XCTAssertTrue(Nudges.due([p], today: today, snoozed: [:]).isEmpty, "\(every)")
            p.lastContacted = ago(t); XCTAssertFalse(Nudges.due([p], today: today, snoozed: [:]).isEmpty, "\(every)")
        }
    }

    func testNeverThenBackToAuto() {
        let p = person(closeness: 3, days: 1000)
        p.remindEveryDays = 0
        XCTAssertTrue(Nudges.due([p], today: today, snoozed: [:]).isEmpty)
        p.remindEveryDays = nil
        XCTAssertFalse(Nudges.due([p], today: today, snoozed: [:]).isEmpty)
    }

    func testChoiceWithSnooze() {
        let p = person(closeness: 1, days: 20); p.remindEveryDays = 14
        XCTAssertFalse(Nudges.due([p], today: today, snoozed: [:]).isEmpty)
        XCTAssertTrue(Nudges.due([p], today: today, snoozed: ["a": today]).isEmpty)
        p.remindEveryDays = 0
        XCTAssertTrue(Nudges.due([p], today: today, snoozed: [:]).isEmpty)
    }

    func testFindCatchUpSkipsNever() {
        var all = PersonInfo.sample()
        let now = ISO8601DateFormatter().date(from: "2026-11-16T12:00:00Z")!
        func ids() -> [String] {
            guard case .people(let a) = Ask.interpret("Who haven’t I talked to in a while?", people: all, now: now) else { return [] }
            return a.matches.map(\.id)
        }
        let first = ids()[0]
        all[all.firstIndex { $0.id == first }!].remindEveryDays = 0
        XCTAssertFalse(ids().contains(first))
    }

    func dayAgo(_ n: Int) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Calendar.current.date(byAdding: .day, value: -n, to: Date())!)
    }

    // M4-1: a moment's date moves lastContacted forward only.
    func addMoment(_ last: String, _ note: String) throws -> (Person, Moment) {
        let ctx = ModelContext(try makeContainer())
        let p = person("dm", closeness: 1, days: 0, last: last); ctx.insert(p)
        Nudges.snooze("dm")
        return (p, PeopleStore.addMoment(to: p, note: note, in: ctx))
    }

    func testPastMomentKeepsLastContactedAndSnooze() throws {
        Nudges.clearSnooze("dm")
        let (p, m) = try addMoment(Capture.today(), "Had coffee yesterday.")
        XCTAssertEqual(m.date, dayAgo(1)); XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertNotNil(Nudges.load()["dm"], "nothing moved, so the snooze stays")
        Nudges.clearSnooze("dm")
    }

    func testNewerMomentMovesAndClears() throws {
        Nudges.clearSnooze("dm")
        let (p, m) = try addMoment(dayAgo(10), "Had coffee yesterday.")
        XCTAssertEqual(p.lastContacted, dayAgo(1)); XCTAssertEqual(m.date, dayAgo(1))
        XCTAssertNil(Nudges.load()["dm"])
        let (q, n) = try addMoment(dayAgo(10), "Caught up over lunch.")
        XCTAssertEqual(n.date, Capture.today()); XCTAssertEqual(q.lastContacted, Capture.today())
        Nudges.clearSnooze("dm")
    }

    func testOlderMomentThanLastContactNoChange() throws {
        Nudges.clearSnooze("dm")
        let (p, m) = try addMoment(dayAgo(2), "Had coffee 3 weeks ago.")
        XCTAssertEqual(m.date, dayAgo(21)); XCTAssertEqual(p.lastContacted, dayAgo(2))
        XCTAssertNotNil(Nudges.load()["dm"])
        Nudges.clearSnooze("dm")
    }

    func testSavedToastLabel() {
        XCTAssertEqual(PeopleStore.savedToast(Moment(id: "a", date: Capture.today(), title: "x")), "New moment saved")
        XCTAssertEqual(PeopleStore.savedToast(Moment(id: "b", date: dayAgo(1), title: "x")), "New moment saved for yesterday")
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "MMM d"
        let d9 = Calendar.current.date(byAdding: .day, value: -9, to: Date())!
        if Calendar.current.isDate(d9, equalTo: Date(), toGranularity: .year) {
            XCTAssertEqual(PeopleStore.savedToast(Moment(id: "c", date: dayAgo(9), title: "x")), "New moment saved for " + f.string(from: d9))
        }
        XCTAssertEqual(PeopleStore.savedToast(Moment(id: "d", date: "2025-11-03", title: "x")), "New moment saved for Nov 3, 2025")
    }

    func testTripOverdueSkipsNever() {
        var all = PersonInfo.sample()
        let now = ISO8601DateFormatter().date(from: "2026-11-16T12:00:00Z")!
        func via() -> [String?] {
            guard case .people(let a) = Ask.interpret("I’m traveling to SF next month. Who can I grab a coffee with?", people: all, now: now) else { return [] }
            return a.matches.map(\.via)
        }
        XCTAssertTrue(via().contains("Overdue to catch up"), "fixture has an overdue Bay person")
        for i in all.indices { all[i].remindEveryDays = 0 }
        XCTAssertFalse(via().contains("Overdue to catch up"))
    }
}
