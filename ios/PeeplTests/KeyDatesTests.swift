import XCTest
import SwiftData
@testable import Peepl

final class KeyDatesTests: XCTestCase {
    func d(_ y: Int, _ m: Int, _ day: Int, _ h: Int = 15) -> Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: day, hour: h))! }
    func next(_ m: Int, _ day: Int, from t: Date) -> Date? { KeyDates.nextOccurrence(month: m, day: day, from: t) }
    func kd(_ label: String, _ m: Int, _ day: Int, year: Int? = nil) -> KeyDate { KeyDate(id: label, label: label, month: m, day: day, year: year) }

    func testTodayTomorrowAndWrap() {
        XCTAssertEqual(next(11, 27, from: d(2026, 11, 27)), d(2026, 11, 27, 0))
        XCTAssertEqual(next(11, 28, from: d(2026, 11, 27)), d(2026, 11, 28, 0))
        XCTAssertEqual(next(1, 2, from: d(2026, 12, 30)), d(2027, 1, 2, 0))
        XCTAssertEqual(next(11, 26, from: d(2026, 11, 27)), d(2027, 11, 26, 0))
    }

    func testLeapDay() {
        XCTAssertEqual(next(2, 29, from: d(2026, 2, 1)), d(2026, 2, 28, 0))
        XCTAssertEqual(next(2, 29, from: d(2027, 3, 1)), d(2028, 2, 29, 0))
        XCTAssertEqual(next(2, 29, from: d(2028, 2, 29)), d(2028, 2, 29, 0))
        XCTAssertEqual(next(2, 29, from: d(2028, 3, 1)), d(2029, 2, 28, 0))
        XCTAssertNil(next(2, 30, from: d(2026, 1, 1)))
        XCTAssertNil(next(13, 1, from: d(2026, 1, 1)))
    }

    func testComingUpWindowOrderAndCap() {
        let t = d(2026, 11, 27)
        let all = [kd("far", 12, 12), kd("edge", 12, 11), kd("today", 11, 27), kd("b", 11, 30), kd("a", 11, 30, year: 1990),
                   kd("past", 11, 26), kd("c", 12, 1), kd("d", 12, 2)]
        let r = KeyDates.comingUp(all, today: t)
        XCTAssertEqual(r.map(\.date.label), ["today", "a", "b", "c", "d"]) // edge (14 days) is 6th, cut; far and past out
        XCTAssertEqual(r.map(\.days), [0, 3, 3, 4, 5])
        XCTAssertEqual(KeyDates.comingUp([kd("edge", 12, 11), kd("far", 12, 12)], today: t).map(\.date.label), ["edge"])
        XCTAssertEqual(KeyDates.comingUp([kd("leap", 2, 29)], today: d(2027, 2, 20)).map(\.days), [8])
    }

    @MainActor func testSaveRejectsLeapDayInNonLeapYear() throws {
        let c = ModelContext(try makeContainer())
        let p = PeopleStore.createPerson(Capture.parsePerson("Met Maya Chen at a run club", people: []), note: "Met Maya Chen at a run club", in: c)
        XCTAssertFalse(PeopleStore.saveKeyDate(nil, of: p, label: "B", month: 2, day: 29, year: 1990, in: c))
        XCTAssertTrue(PeopleStore.saveKeyDate(nil, of: p, label: "B", month: 2, day: 29, year: 1992, in: c))
        XCTAssertTrue(PeopleStore.saveKeyDate(nil, of: p, label: "C", month: 2, day: 29, year: nil, in: c))
        XCTAssertEqual(p.keyDates.count, 2)
    }
}
