import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class BackupTests: XCTestCase {
    override func setUp() { NameFixes.store = UserDefaults(suiteName: "backup-tests-\(UUID().uuidString)")! }

    @discardableResult
    func add(_ ctx: ModelContext, _ id: String, last: String = "2026-01-01", knows: [String] = [], moments: Int = 1) -> Person {
        let pl = Place(city: "X", lat: 0, lng: 0)
        let p = Person(id: id, name: "Name \(id)", context: "social", alsoContext: nil, profession: "Job", story: "Story", tags: ["a"],
                       from: pl, met: pl, livesNow: pl, lifeStage: nil, lastContacted: last, knows: knows, mutualNotes: knows.reduce(into: [:]) { $0[$1] = "note" }, closeness: 2)
        ctx.insert(p)
        p.addTodo(id: "\(id)-t1", text: "first"); p.addTodo(id: "\(id)-t0", text: "second")
        for i in 0..<moments { p.moments.append(Moment(id: "\(id)-m\(i)", date: "2026-01-0\(i % 9 + 1)", title: "T\(i)", text: "text")) }
        try? ctx.save()
        return p
    }
    func all(_ ctx: ModelContext) throws -> [Person] { try ctx.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.id)])) }
    func fileOf(_ ctx: ModelContext) throws -> BackupFile { try BackupFile.read(Data(contentsOf: BackupFile.export(people: all(ctx)))) }

    func testRoundTrip() throws {
        let a = ModelContext(try makeContainer())
        add(a, "p1", knows: ["p2"]); add(a, "p2", moments: 3)
        NameFixes.store.set(["jorden": "Jordan"], forKey: NameFixes.key)
        let data = try Data(contentsOf: BackupFile.export(people: all(a)))
        XCTAssertEqual(try BackupFile.read(data).counts?.moments, 4)
        let b = ModelContext(try makeContainer())
        NameFixes.store.removeObject(forKey: NameFixes.key)
        try BackupFile.read(data).restore(into: b, mode: .replace)
        let ps = try all(b)
        XCTAssertEqual(ps.map(\.id), ["p1", "p2"])
        XCTAssertEqual(ps[0].orderedTodos.map(\.text), ["first", "second"])
        XCTAssertEqual(ps[0].mutualNotes, ["p2": "note"])
        XCTAssertEqual(ps[1].moments.count, 3)
        XCTAssertEqual(NameFixes.store.dictionary(forKey: NameFixes.key) as? [String: String], ["jorden": "Jordan"])
    }

    func testWeakFlagRoundTrips() throws {
        let a = ModelContext(try makeContainer())
        add(a, "p1", knows: ["p2"]).weakKnows = ["p2"]; add(a, "p2", knows: ["p1"])
        let data = try Data(contentsOf: BackupFile.export(people: all(a)))
        let b = ModelContext(try makeContainer())
        try BackupFile.read(data).restore(into: b, mode: .replace)
        XCTAssertEqual(try all(b).map(\.weakKnows), [["p2"], []])
    }

    func testMergeKeepsBothAndNeverDeletes() throws {
        let src = ModelContext(try makeContainer()); add(src, "b")
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); add(ctx, "a")
        NameFixes.store.set(["x": "mine"], forKey: NameFixes.key)
        let r = try f.restore(into: ctx, mode: .merge)
        XCTAssertEqual(try all(ctx).map(\.id), ["a", "b"]); XCTAssertEqual(r.added, 1)
    }

    func testMergeClashPicksNewerLastContacted() throws {
        let src = ModelContext(try makeContainer()); add(src, "p", last: "2026-05-01")
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); let p = add(ctx, "p", last: "2026-03-01"); p.name = "Old"
        try f.restore(into: ctx, mode: .merge)
        XCTAssertEqual(try all(ctx)[0].name, "Name p")
        let ctx2 = ModelContext(try makeContainer()); let q = add(ctx2, "p", last: "2026-09-01"); q.name = "Mine"
        try f.restore(into: ctx2, mode: .merge)
        XCTAssertEqual(try all(ctx2)[0].name, "Mine")
    }

    func testMergeKeptPersonGainsMissingMoments() throws {
        let src = ModelContext(try makeContainer()); let s = add(src, "p", last: "2026-01-01")
        s.moments.append(Moment(id: "extra", date: "2026-01-01", title: "E")); try src.save()
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); add(ctx, "p", last: "2026-06-01")
        try f.restore(into: ctx, mode: .merge)
        XCTAssertTrue(try all(ctx)[0].moments.contains { $0.id == "extra" })
    }

    func testReplaceRemovesOthersAndCleansLinks() throws {
        let src = ModelContext(try makeContainer()); add(src, "a")
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); add(ctx, "a", knows: ["z"]); add(ctx, "z")
        try f.restore(into: ctx, mode: .replace)
        XCTAssertEqual(try all(ctx).map(\.id), ["a"])
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Moment>()), 1)
    }

    func testBadFilesChangeNothing() throws {
        let ctx = ModelContext(try makeContainer()); add(ctx, "a")
        let good = try Data(contentsOf: BackupFile.export(people: all(ctx)))
        let json = String(decoding: good, as: UTF8.self)
        XCTAssertThrowsError(try BackupFile.read(Data("not json".utf8)))
        XCTAssertTrue(json.contains("\"version\" : 2"))
        let newer = json.replacingOccurrences(of: "\"version\" : 2", with: "\"version\" : 3")
        XCTAssertThrowsError(try BackupFile.read(Data(newer.utf8))) { XCTAssertTrue($0.localizedDescription.contains("newer version")) }
        var dup = try BackupFile.read(good); dup.people.append(dup.people[0])
        XCTAssertThrowsError(try BackupFile.read(JSONEncoder().encode(dup)))
        var dupKey = try BackupFile.read(good)
        dupKey.people[0].keyDates = [.init(id: "k", label: "A", month: 1, day: 1), .init(id: "k", label: "B", month: 2, day: 2)]
        XCTAssertThrowsError(try BackupFile.read(JSONEncoder().encode(dupKey)))
        var badMonth = try BackupFile.read(good); badMonth.people[0].keyDates = [.init(id: "k", label: "A", month: 13, day: 1)]
        XCTAssertThrowsError(try BackupFile.read(JSONEncoder().encode(badMonth)))
        var badDate = try BackupFile.read(good); badDate.people[0].updatedAt = "yesterday"
        XCTAssertThrowsError(try BackupFile.read(JSONEncoder().encode(badDate)))
        XCTAssertEqual(try all(ctx).count, 1)
        XCTAssertEqual(try all(ctx)[0].name, "Name a"); XCTAssertEqual(try all(ctx)[0].moments.count, 1)
    }

    func testExportThatFailsItsCheckLeavesNoTempFile() throws {
        let ctx = ModelContext(try makeContainer()); let p = add(ctx, "a")
        let url = BackupFile.exportURL()
        try? FileManager.default.removeItem(at: url)
        XCTAssertThrowsError(try BackupFile.export(people: [p, p])) // the same id twice fails read()
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        let ok = try BackupFile.export(people: [p])
        XCTAssertEqual(ok, url)
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        BackupReminder.cleanup(ok)
    }

    func testOldFileWithoutNewFieldsDecodes() throws {
        let f = try BackupFile.read(Data(#"{"version":1,"people":[],"nameFixes":{}}"#.utf8))
        XCTAssertNil(f.exportedAt); XCTAssertNil(f.counts)
    }

    // MARK: version 2

    func fixtureV1() throws -> BackupFile {
        let b = Bundle(for: BackupTests.self)
        let url = try XCTUnwrap(b.url(forResource: "backup-v1", withExtension: "json", subdirectory: "Fixtures") ?? b.url(forResource: "backup-v1", withExtension: "json"))
        return try BackupFile.read(Data(contentsOf: url))
    }

    func checkFixture(_ ctx: ModelContext) throws {
        let ps = try all(ctx).filter { $0.id.hasPrefix("fx-") }
        XCTAssertEqual(ps.map(\.id), ["fx-a", "fx-b", "fx-c"])
        XCTAssertEqual(ps.map(\.closeness), [3, 1, 2])
        for p in ps {
            XCTAssertEqual(p.moments.count, 3); XCTAssertEqual(p.orderedTodos.map(\.done), [true, false])
            XCTAssertNil(p.updatedAt); XCTAssertNil(p.remindEveryDays); XCTAssertFalse(p.metDateUnknown)
            XCTAssertEqual(p.removedItemIds, []); XCTAssertEqual(p.keyDates.count, 0)
        }
    }

    func testV1FixtureRestoresWithMergeAndReplace() throws {
        let f = try fixtureV1()
        XCTAssertEqual(f.version, 1)
        let merged = ModelContext(try makeContainer()); add(merged, "mine")
        let r = try f.restore(into: merged, mode: .merge)
        XCTAssertEqual(r.added, 3); try checkFixture(merged); XCTAssertEqual(try all(merged).count, 4)
        let replaced = ModelContext(try makeContainer()); add(replaced, "mine")
        try f.restore(into: replaced, mode: .replace)
        try checkFixture(replaced); XCTAssertEqual(try all(replaced).count, 3)
    }

    func testV2RoundTripsNewFields() throws {
        let a = ModelContext(try makeContainer())
        let p = add(a, "p"); let when = Date(timeIntervalSince1970: 1_790_000_000.123)
        p.updatedAt = when; p.remindEveryDays = 0; p.metDateUnknown = true; p.removedItemIds = ["gone-1", "gone-2"]
        p.keyDates = [KeyDate(id: "k1", label: "Birthday", month: 2, day: 29), KeyDate(id: "k2", label: "Anniversary", month: 6, day: 1, year: 2020)]
        add(a, "q") // v2 person with no new fields set
        try a.save()
        let data = try Data(contentsOf: BackupFile.export(people: all(a)))
        XCTAssertEqual(try BackupFile.read(data).version, 2)
        let b = ModelContext(try makeContainer())
        try BackupFile.read(data).restore(into: b, mode: .replace)
        let ps = try all(b), r = ps[0]
        XCTAssertEqual(try XCTUnwrap(r.updatedAt).timeIntervalSince1970, when.timeIntervalSince1970, accuracy: 0.001)
        XCTAssertEqual(r.remindEveryDays, 0); XCTAssertTrue(r.metDateUnknown); XCTAssertEqual(r.removedItemIds, ["gone-1", "gone-2"])
        let k = r.keyDates.sorted { $0.id < $1.id }
        XCTAssertEqual(k.map(\.id), ["k1", "k2"]); XCTAssertEqual(k.map(\.label), ["Birthday", "Anniversary"])
        XCTAssertEqual(k.map(\.month), [2, 6]); XCTAssertEqual(k.map(\.day), [29, 1]); XCTAssertEqual(k.map(\.year), [nil, 2020])
        XCTAssertNil(ps[1].updatedAt); XCTAssertNil(ps[1].remindEveryDays); XCTAssertFalse(ps[1].metDateUnknown); XCTAssertEqual(ps[1].keyDates.count, 0)
        // a merge into the same phone again changes nothing (no duplicated key dates)
        try BackupFile.read(data).restore(into: b, mode: .merge)
        XCTAssertEqual(try all(b)[0].keyDates.count, 2)
    }

    func testPhoneEditSurvivesOlderFile() throws {
        let t0 = Date(timeIntervalSince1970: 1_790_000_000)
        // the file would win on today's rule (newer contact, more moments) but its updatedAt is older
        let src = ModelContext(try makeContainer()); let s = add(src, "p", last: "2026-09-01", moments: 3); s.updatedAt = t0; try src.save()
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); let p = add(ctx, "p", last: "2026-01-01"); p.name = "Edited"; p.updatedAt = t0.addingTimeInterval(60)
        try f.restore(into: ctx, mode: .merge)
        XCTAssertEqual(try all(ctx)[0].name, "Edited")
        XCTAssertEqual(try all(ctx)[0].moments.count, 3) // still gains the file's other moments
        // a file with an updatedAt beats a phone without one, even with an older contact date
        let ctx2 = ModelContext(try makeContainer()); let q = add(ctx2, "p", last: "2026-12-01", moments: 5); q.name = "No stamp"
        try f.restore(into: ctx2, mode: .merge)
        XCTAssertEqual(try all(ctx2)[0].name, "Name p")
        // a phone with an updatedAt beats a version 1 style file without one
        let old = ModelContext(try makeContainer()); add(old, "p", last: "2026-12-01", moments: 5)
        let v1 = try fileOf(old)
        XCTAssertNil(v1.people[0].updatedAt)
        let ctx3 = ModelContext(try makeContainer()); let m = add(ctx3, "p", last: "2026-01-01"); m.name = "Stamped"; m.updatedAt = t0
        try v1.restore(into: ctx3, mode: .merge)
        XCTAssertEqual(try all(ctx3)[0].name, "Stamped")
        // Replace still makes the phone match the file
        let ctx4 = ModelContext(try makeContainer()); let n = add(ctx4, "p"); n.name = "Newer"; n.updatedAt = t0.addingTimeInterval(999)
        try f.restore(into: ctx4, mode: .replace)
        XCTAssertEqual(try all(ctx4)[0].name, "Name p")
        XCTAssertEqual(try all(ctx4)[0].updatedAt, t0)
    }

    func testMergeKeepsHeldItemsListedRemovedInFile() throws {
        let src = ModelContext(try makeContainer()); let s = add(src, "p", moments: 2); s.removedItemIds = ["p-m1"]
        s.updatedAt = Date(timeIntervalSince1970: 1_790_000_000); try src.save()
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); let p = add(ctx, "p", moments: 2); p.updatedAt = s.updatedAt!.addingTimeInterval(60); try ctx.save()
        try f.restore(into: ctx, mode: .merge)
        var r = try all(ctx)[0]
        XCTAssertTrue(r.moments.contains { $0.id == "p-m1" }); XCTAssertFalse(r.removedItemIds.contains("p-m1"))
        try f.restore(into: ctx, mode: .merge)
        r = try all(ctx)[0]
        XCTAssertTrue(r.moments.contains { $0.id == "p-m1" }); XCTAssertFalse(r.removedItemIds.contains("p-m1"))
    }

    func testPhoneWinsKeepsFileTodoDoneState() throws {
        let t0 = Date(timeIntervalSince1970: 1_790_000_000)
        let src = ModelContext(try makeContainer()); let s = add(src, "p"); s.updatedAt = t0
        s.addTodo(id: "p-t2", text: "third"); s.todos.first { $0.id == "p-t2" }?.done = true; try src.save()
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer()); let p = add(ctx, "p"); p.updatedAt = t0.addingTimeInterval(60); try ctx.save()
        try f.restore(into: ctx, mode: .merge)
        XCTAssertEqual(try all(ctx)[0].todos.first { $0.id == "p-t2" }?.done, true)
    }

    func testRemovedItemsStayRemovedOnMerge() throws {
        let t0 = Date(timeIntervalSince1970: 1_790_000_000)
        let src = ModelContext(try makeContainer()); let s = add(src, "p", moments: 2)
        s.keyDates = [KeyDate(id: "k1", label: "Birthday", month: 5, day: 4)]; s.removedItemIds = ["from-file"]; s.updatedAt = t0; try src.save()
        let f = try fileOf(src)
        for phoneNewer in [true, false] {
            let ctx = ModelContext(try makeContainer()); let p = add(ctx, "p", moments: 1)
            // the phone deleted moment m1, to-do t0 and the birthday since that backup
            p.todos.filter { $0.id == "p-t0" }.forEach(ctx.delete)
            p.removedItemIds = ["p-m1", "p-t0", "k1"]; p.updatedAt = t0.addingTimeInterval(phoneNewer ? 60 : -60); try ctx.save()
            try f.restore(into: ctx, mode: .merge)
            let r = try all(ctx)[0]
            XCTAssertEqual(r.moments.map(\.id), ["p-m0"], "phoneNewer \(phoneNewer)")
            XCTAssertEqual(r.todos.map(\.id), ["p-t1"], "phoneNewer \(phoneNewer)")
            XCTAssertEqual(r.keyDates.count, 0, "phoneNewer \(phoneNewer)")
            XCTAssertEqual(Set(r.removedItemIds), ["p-m1", "p-t0", "k1", "from-file"], "phoneNewer \(phoneNewer)")
            XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Moment>()), 1)
        }
    }

    func testFiveHundredRestoreIsFast() throws {
        let src = ModelContext(try makeContainer())
        for i in 0..<500 { add(src, "p\(i)", moments: 2) }
        let f = try fileOf(src)
        let ctx = ModelContext(try makeContainer())
        let t = Date()
        try f.restore(into: ctx, mode: .replace)
        XCTAssertLessThan(Date().timeIntervalSince(t), 5)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 500)
    }
}
