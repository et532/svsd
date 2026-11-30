import XCTest
import SwiftData
@testable import Peepl

/// "Last talked" follows real meeting dates; notes make to-dos from follow-ups and goals only.
@MainActor
final class LastTalkedTests: XCTestCase {
    private func reset() { for k in [PeopleStore.marksKey, Nudges.key] { UserDefaults.standard.removeObject(forKey: k) } }
    override func setUp() async throws { reset() }
    override func tearDown() async throws { reset() }

    private func create(_ note: String, _ ctx: ModelContext) -> Person {
        PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
    }

    private func person(_ ctx: ModelContext, last: String, moments: [String]) -> Person {
        let nowhere = Place(city: "Unknown", lat: 0, lng: 0)
        let p = Person(id: "lt", name: "Pat", context: "social", alsoContext: nil, profession: "", story: "", tags: ["a"],
                       from: nowhere, met: nowhere, livesNow: nowhere, lifeStage: nil, lastContacted: last, knows: [], mutualNotes: [:], closeness: nil)
        ctx.insert(p)
        p.moments = moments.enumerated().map { Moment(id: "m\($0.offset)", date: $0.element, title: "m", firstMeeting: $0.offset == 0) }
        return p
    }

    private func moment(_ p: Person, _ i: Int) -> Moment { p.moments.first { $0.id == "m\(i)" }! }
    private func edit(_ p: Person, _ i: Int, _ date: String, _ ctx: ModelContext) {
        PeopleStore.editMoment(moment(p, i), of: p, title: "t", note: "", date: date, in: ctx)
    }
    private func setMark(_ day: String) { UserDefaults.standard.set(["lt": day], forKey: PeopleStore.marksKey) }

    private func yesterday() -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Calendar.current.date(byAdding: .day, value: -1, to: Date())!)
    }

    func testContactDay() {
        let today = "2026-11-10"
        let rows = [("2026-03", "2026-03-31"), ("2026-04", "2026-04-30"), ("2023", "2023-12-31"),
                    ("2024-02", "2024-02-29"), ("2025-02", "2025-02-28"),
                    ("2026-11", today), ("2026", today), ("2027-01-01", today), ("2026-03-05", "2026-03-05")]
        for (date, want) in rows { XCTAssertEqual(PeopleStore.contactDay(date, today: today), want, date) }
    }

    func testCreatePersonLastTalkedFollowsTheMeetingDate() throws {
        let ctx = ModelContext(try makeContainer())
        let rows = [("Met Sam Rivera in March 2022 at a book club", "2022-03", "2022-03-31"),
                    ("Met Lee Wong in 2019 at a book club", "2019", "2019-12-31"),
                    ("Met Ana Cruz yesterday at a book club", yesterday(), yesterday()),
                    ("Met Pat Lowe in college", Capture.today(), Capture.today()),
                    ("Met Jo Park at a book club", Capture.today(), Capture.today())]
        for (note, first, last) in rows {
            let p = create(note, ctx)
            XCTAssertEqual(p.moments.first(where: \.firstMeeting)?.date, first, note)
            XCTAssertEqual(p.lastContacted, last, note)
        }
    }

    func testMarkIsWrittenKeptOnDeleteAndClearedOnReuseOfTheId() throws {
        let ctx = ModelContext(try makeContainer())
        let p = create("Met Sam Rivera at a book club", ctx), id = p.id
        PeopleStore.talkedToday(p, in: ctx)
        XCTAssertEqual(PeopleStore.talkedMarks()[id], Capture.today())
        PeopleStore.delete([p], in: ctx)
        XCTAssertEqual(PeopleStore.talkedMarks()[id], Capture.today(), "Undo needs it")
        XCTAssertEqual(create("Met Sam Rivera at a book club", ctx).id, id)
        XCTAssertNil(PeopleStore.talkedMarks()[id])
    }

    func testAddNoteMovesForwardAndClearsSnooze() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-01-05", moments: ["2026-01-05"])
        Nudges.snooze("lt")
        let m = PeopleStore.addNote(Draft(), note: "Coffee", to: p, in: ctx)
        XCTAssertEqual(m.date, Capture.today()); XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertNil(Nudges.load()["lt"])
    }

    func testAddNoteNeverMovesBackward() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2999-01-01", moments: [])
        Nudges.snooze("lt")
        PeopleStore.addNote(Draft(), note: "Coffee", to: p, in: ctx)
        XCTAssertEqual(p.lastContacted, "2999-01-01"); XCTAssertNotNil(Nudges.load()["lt"])
    }

    func testEditingAMomentLaterMovesForwardAndClearsSnooze() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-03-10", moments: ["2026-01-05", "2026-02-01", "2026-03-10"])
        Nudges.snooze("lt")
        edit(p, 1, "2026-02-20", ctx) // later, but not past last talked
        XCTAssertEqual(p.lastContacted, "2026-03-10"); XCTAssertNotNil(Nudges.load()["lt"])
        edit(p, 1, "2026-04-02", ctx)
        XCTAssertEqual(p.lastContacted, "2026-04-02"); XCTAssertNil(Nudges.load()["lt"])
    }

    func testEditWithoutADateChangeLeavesLastTalkedAlone() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-01-05", moments: ["2026-01-05", "2026-03-01"]) // old data: a newer moment
        edit(p, 1, "2026-03-01", ctx)
        XCTAssertEqual(p.lastContacted, "2026-01-05")
        edit(p, 1, "2026-02-01", ctx) // earlier, and it did not set last talked
        XCTAssertEqual(p.lastContacted, "2026-01-05")
    }

    func testRecalculationWithPartialDates() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2024-02-29", moments: ["2023", "2024-02"])
        PeopleStore.deleteMoment(moment(p, 1), of: p, in: ctx)
        XCTAssertEqual(p.lastContacted, "2023-12-31")
        edit(p, 0, "2022-06", ctx)
        XCTAssertEqual(p.lastContacted, "2022-06-30")
    }

    func testRecalculationKeepsAMarkOnTheDeletedDay() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-03-10", moments: ["2026-01-05", "2026-03-10"])
        setMark("2026-03-10")
        PeopleStore.deleteMoment(moment(p, 1), of: p, in: ctx)
        XCTAssertEqual(p.lastContacted, "2026-03-10")
    }

    func testRecalculationTakesALaterMarkOverOlderMoments() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-03-10", moments: ["2026-01-05", "2026-03-10"])
        setMark("2026-02-15")
        edit(p, 1, "2026-01-20", ctx)
        XCTAssertEqual(p.lastContacted, "2026-02-15")
    }

    func testRecalculationWithNothingLeftKeepsTheValue() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-03-10", moments: [])
        p.moments = [Moment(id: "only", date: "2026-03-10", title: "m")]
        PeopleStore.deleteMoment(p.moments[0], of: p, in: ctx)
        XCTAssertEqual(p.lastContacted, "2026-03-10")
    }

    func testLifeStageLabelOnlyWithoutADateInTheStory() throws {
        let ctx = ModelContext(try makeContainer())
        let p = create("Ran into Sam Rivera yesterday, we were in college together", ctx)
        XCTAssertEqual(p.lifeStage, "college")
        XCTAssertEqual(MetDate.label(for: p), MetDate.label(yesterday(), lifeStage: nil))
        // saved before the flag: no date in the story, both days "today" at creation
        let old = create("Met Pat Lowe in college", ctx)
        old.metDateUnknown = false
        old.lastContacted = "2025-03-01"; old.moments[0].date = "2025-03-01"
        XCTAssertEqual(MetDate.label(for: old), "Met in college")
    }

    func testLifeStageLabelSurvivesALaterNoteUntilTheMeetingDateIsEdited() throws {
        let ctx = ModelContext(try makeContainer())
        XCTAssertFalse(create("Ran into Sam Rivera yesterday, we were in college together", ctx).metDateUnknown, "has a date")
        XCTAssertFalse(create("Met Jo Park at a book club", ctx).metDateUnknown, "no life stage")
        let p = create("Met Pat Lowe in college", ctx)
        XCTAssertTrue(p.metDateUnknown)
        let first = try XCTUnwrap(p.moments.first(where: \.firstMeeting))
        first.date = "2025-03-01"; p.lastContacted = "2025-03-01" // created on an earlier day
        PeopleStore.addNote(Draft(), note: "Coffee", to: p, in: ctx)
        XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertEqual(MetDate.label(for: p), "Met in college")
        PeopleStore.editMoment(first, of: p, title: "t", note: "", date: "2014-09-01", in: ctx)
        XCTAssertFalse(p.metDateUnknown)
        XCTAssertEqual(MetDate.label(for: p), "Met Sep 2014")
    }

    func testOlderDatelessPeopleKeepTheLabelThroughEveryLastTalkedChange() throws {
        let ctx = ModelContext(try makeContainer())
        let changes: [(String, (Person) -> Void)] = [
            ("addNote", { PeopleStore.addNote(Draft(), note: "Coffee", to: $0, in: ctx) }),
            ("addMoment", { PeopleStore.addMoment(to: $0, note: "Coffee", in: ctx) }),
            ("talkedToday", { PeopleStore.talkedToday($0, in: ctx) }),
            ("edit forward", { self.edit($0, 1, "2025-05-01", ctx) }),
            ("delete", { PeopleStore.deleteMoment(self.moment($0, 1), of: $0, in: ctx) }),
        ]
        for (name, change) in changes {
            // saved before the flag; the newer m2 is what a delete falls back to
            let p = person(ctx, last: "2025-03-01", moments: ["2025-03-01", "2025-03-01", "2025-04-01"])
            p.lifeStage = "college"
            XCTAssertEqual(MetDate.label(for: p), "Met in college", name)
            change(p)
            XCTAssertNotEqual(p.lastContacted, "2025-03-01", name)
            XCTAssertEqual(MetDate.label(for: p), "Met in college", name)
            edit(p, 0, "2014-09-01", ctx)
            XCTAssertFalse(p.metDateUnknown, name)
            XCTAssertEqual(MetDate.label(for: p), "Met Sep 2014", name)
            PeopleStore.delete([p], in: ctx)
        }
    }

    func testEditingAnOlderDatelessFirstMeetingForwardShowsItsDate() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2025-03-01", moments: ["2025-03-01"])
        p.lifeStage = "college"
        edit(p, 0, "2025-06-01", ctx) // also moves last talked: the flag must not come back
        XCTAssertEqual(p.lastContacted, "2025-06-01"); XCTAssertFalse(p.metDateUnknown)
        XCTAssertEqual(MetDate.label(for: p), "Met Jun 2025")
    }

    func testADatedPersonIsNotFlaggedByALastTalkedChange() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2025-04-01", moments: ["2025-03-01"])
        p.lifeStage = "college"
        PeopleStore.talkedToday(p, in: ctx)
        XCTAssertFalse(p.metDateUnknown); XCTAssertEqual(MetDate.label(for: p), "Met Mar 2025")
    }

    func testTodosAreFollowUpsAndGoalsOnly() {
        var d = Draft(); d.remember = "loves trail running"
        XCTAssertEqual(Capture.todosOf(d), [])
        d.goal = "Wants to train for a half marathon"; d.follow = "owe her an intro"
        XCTAssertEqual(Capture.todosOf(d), ["Owe her an intro", "Ask about their plan to train for a half marathon"])
        d.follow = nil; d.goal = "WANT TO open a bakery"
        XCTAssertEqual(Capture.todosOf(d), ["Ask about their plan to open a bakery"])
        d.follow = "catch up and grab coffee"; d.goal = "Wants to catch up and grab coffee"
        XCTAssertEqual(Capture.todosOf(d), ["Catch up and grab coffee"])
    }

    func testCreatePersonTodosAndTags() throws {
        let ctx = ModelContext(try makeContainer())
        let p = create("Met Sam Rivera at a pickleball meetup, loves trail running, wants to train for a half marathon. Owe her an intro.", ctx)
        XCTAssertEqual(p.orderedTodos.map(\.text), ["Owe her an intro", "Ask about their plan to train for a half marathon"])
        XCTAssertTrue(p.tags.contains("trail running"))
    }

    func testAddNoteTagsTheInterestOnceAndAddsNoTodo() throws {
        let ctx = ModelContext(try makeContainer())
        let p = person(ctx, last: "2026-01-05", moments: [])
        var d = Draft(); d.remember = "loves pottery"
        PeopleStore.addNote(d, note: "Loves pottery", to: p, in: ctx)
        PeopleStore.addNote(d, note: "Loves pottery", to: p, in: ctx)
        XCTAssertEqual(p.tags, ["a", "pottery"]); XCTAssertTrue(p.todos.isEmpty)
    }

    /// The profile line and the Add card's month-year, for `last` with these moment dates.
    private func wording(_ last: String, _ moments: [String], mark: String? = nil, today: String = "2026-11-10") -> [String] {
        [LastTalked.line(last, moments: moments, mark: mark, today: today),
         LastTalked.monthYear(LastTalked.shown(last, moments: moments, mark: mark))]
    }

    func testLastTalkedWordingForFullDates() {
        XCTAssertEqual(wording("2026-11-10", ["2026-11-10"]), ["Today", "Nov 2026"])
        XCTAssertEqual(wording("2026-11-09", ["2026-11-09"]), ["Yesterday", "Nov 2026"])
        XCTAssertEqual(wording("2025-12-31", [], today: "2026-01-01"), ["Yesterday", "Dec 2025"])
        XCTAssertEqual(wording("2026-03-05", ["2026-03-05"]), ["Mar 5, 2026", "Mar 2026"])
        XCTAssertEqual(wording("2026-03-05", []), ["Mar 5, 2026", "Mar 2026"], "no moment on it, no partial one around it")
    }

    func testLastTalkedNeverInventsADayForAPartialDate() {
        XCTAssertEqual(wording("2023-12-31", ["2023"]), ["2023", "2023"])
        XCTAssertEqual(wording("2023-12-31", ["2023-12"]), ["Dec 2023", "Dec 2023"])
        XCTAssertEqual(wording("2023-12-31", ["2023", "2023-12"]), ["Dec 2023", "Dec 2023"], "the finer one")
        XCTAssertEqual(wording("2026-11-10", ["2026"]), ["2026", "2026"], "clamped to the day added, even when that is today")
        XCTAssertEqual(wording("2026-11-02", ["2026-11"]), ["Nov 2026", "Nov 2026"], "clamped, an earlier day in the period")
        XCTAssertEqual(wording("2025-03-05", ["2023"]), ["Mar 5, 2025", "Mar 2025"], "outside the period")
    }

    func testARealDayWinsOverAPartialDate() {
        XCTAssertEqual(wording("2023-12-31", ["2023", "2023-12-31"]), ["Dec 31, 2023", "Dec 2023"])
        XCTAssertEqual(wording("2026-11-10", ["2026-11"], mark: "2026-11-10"), ["Today", "Nov 2026"])
        XCTAssertEqual(wording("2026-11-02", ["2026"], mark: "2026-11-02"), ["Nov 2, 2026", "Nov 2026"])
        XCTAssertEqual(wording("2023-12-31", ["2023"], mark: "2022-01-01"), ["2023", "2023"], "a mark on another day does not")
    }

    func testLastTalkedWordingAfterCreatingFromAYear() throws {
        let ctx = ModelContext(try makeContainer())
        let p = create("Met Lee Wong in 2019 at a book club", ctx)
        func line() -> String { LastTalked.line(p.lastContacted, moments: p.moments.map(\.date), mark: PeopleStore.talkedMarks()[p.id]) }
        XCTAssertEqual(line(), "2019")
        PeopleStore.talkedToday(p, in: ctx)
        XCTAssertEqual(line(), "Today")
    }

    /// `lastContacted` is already today, but the line reads the year: marking must still turn it into "Today".
    func testMarkingTalkedTodayOverAClampedMeetingReadsToday() throws {
        let ctx = ModelContext(try makeContainer())
        let year = String(Capture.today().prefix(4))
        let p = create("Met Lee Wong in \(year) at a book club", ctx)
        func line() -> String { LastTalked.line(p.lastContacted, moments: p.moments.map(\.date), mark: PeopleStore.talkedMarks()[p.id]) }
        XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertEqual(line(), year)
        PeopleStore.talkedToday(p, in: ctx)
        XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertEqual(line(), "Today")
    }

    func testUntouchedDatePickerKeepsTheStoredString() {
        for stored in ["2023", "2023-05", "2023-05-10"] {
            XCTAssertEqual(MomentEditView.savedDate(MomentEditView.pickerDay(stored), stored: stored), stored)
        }
        let other = Calendar.current.date(byAdding: .day, value: -1, to: MomentEditView.pickerDay("2023-05"))!
        XCTAssertEqual(MomentEditView.savedDate(other, stored: "2023-05"), "2023-05-30")
    }
}
