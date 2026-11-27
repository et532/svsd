import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class KeyDateStoreTests: XCTestCase {
    override func setUp() { NameFixes.store = UserDefaults(suiteName: "keydate-tests-\(UUID().uuidString)")! }

    func person(_ ctx: ModelContext, _ id: String = "p1") -> Person {
        let pl = Place(city: "X", lat: 0, lng: 0)
        let p = Person(id: id, name: "Name \(id)", context: "social", alsoContext: nil, profession: "Job", story: "Story", tags: [],
                       from: pl, met: pl, livesNow: pl, lifeStage: nil, lastContacted: "2026-01-01", knows: [], mutualNotes: [:], closeness: 2)
        ctx.insert(p); try? ctx.save()
        return p
    }

    func testRemindMeSetsAndStamps() throws {
        let ctx = ModelContext(try makeContainer()); let p = person(ctx)
        for v in [14, 0, nil, 180] as [Int?] {
            p.updatedAt = nil
            PeopleStore.setRemind(v, of: p, in: ctx)
            XCTAssertEqual(p.remindEveryDays, v); XCTAssertNotNil(p.updatedAt)
        }
    }

    func testAddEditDeleteKeyDate() throws {
        let ctx = ModelContext(try makeContainer()); let p = person(ctx)
        XCTAssertTrue(PeopleStore.saveKeyDate(nil, of: p, label: "  Birthday ", month: 2, day: 29, year: nil, in: ctx))
        let k = try XCTUnwrap(p.keyDates.first)
        XCTAssertEqual(k.label, "Birthday"); XCTAssertNil(k.year)
        XCTAssertTrue(PeopleStore.saveKeyDate(k, of: p, label: "Anniversary", month: 6, day: 1, year: 2020, in: ctx))
        XCTAssertEqual(p.keyDates.count, 1); XCTAssertEqual([k.label, "\(k.month)/\(k.day)/\(k.year!)"], ["Anniversary", "6/1/2020"])
        XCTAssertFalse(PeopleStore.saveKeyDate(nil, of: p, label: "Bad", month: 2, day: 30, year: nil, in: ctx))
        XCTAssertFalse(PeopleStore.saveKeyDate(nil, of: p, label: "  ", month: 3, day: 1, year: nil, in: ctx))
        XCTAssertEqual(p.keyDates.count, 1)
        let id = k.id
        PeopleStore.deleteKeyDate(k, of: p, in: ctx)
        XCTAssertEqual(p.keyDates.count, 0); XCTAssertTrue(p.removedItemIds.contains(id))
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<KeyDate>()), 0)
    }

    func testKeyDatesGoWithTheirPerson() throws {
        let ctx = ModelContext(try makeContainer()); let a = person(ctx, "a"), b = person(ctx, "b")
        PeopleStore.saveKeyDate(nil, of: a, label: "Birthday", month: 5, day: 4, year: nil, in: ctx)
        PeopleStore.saveKeyDate(nil, of: b, label: "Birthday", month: 5, day: 5, year: nil, in: ctx)
        PeopleStore.delete([a], in: ctx)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<KeyDate>()).map(\.day), [5])
    }

    func testKeyDatesAndRemindSurviveMergeAndReplaceRestore() throws {
        let src = ModelContext(try makeContainer()); let s = person(src)
        PeopleStore.saveKeyDate(nil, of: s, label: "Birthday", month: 2, day: 29, year: nil, in: src)
        PeopleStore.saveKeyDate(nil, of: s, label: "Anniversary", month: 6, day: 1, year: 2020, in: src)
        PeopleStore.setRemind(0, of: s, in: src)
        let f = try BackupFile.read(Data(contentsOf: BackupFile.export(people: src.fetch(FetchDescriptor<Person>()))))
        XCTAssertEqual(f.version, 2)
        for mode in [BackupFile.Mode.merge, .replace] {
            let dst = ModelContext(try makeContainer())
            if mode == .replace { _ = person(dst, "other") }
            try f.restore(into: dst, mode: mode)
            let r = try XCTUnwrap(dst.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == "p1" })).first)
            XCTAssertEqual(r.keyDates.map(\.label).sorted(), ["Anniversary", "Birthday"], "\(mode)")
            XCTAssertEqual(r.remindEveryDays, 0, "\(mode)")
        }
    }
}
