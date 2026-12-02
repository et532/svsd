import XCTest
import CoreData
import SwiftData
@testable import Peepl

/// The unversioned store from the old app (Fixtures/fixture.store, made in M0) must open in the current schema with nothing lost.
final class MigrationTests: XCTestCase {
    private var dir: URL!
    private var store: URL { dir.appendingPathComponent("fixture.store") }

    override func setUpWithError() throws {
        let fm = FileManager.default
        dir = fm.temporaryDirectory.appendingPathComponent("migtest-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let b = Bundle(for: MigrationTests.self)
        for ext in ["", "-wal", "-shm"] {
            let name = "fixture.store" + ext
            let src = try XCTUnwrap(b.url(forResource: name, withExtension: nil, subdirectory: "Fixtures") ?? b.url(forResource: name, withExtension: nil), "missing fixture \(name)")
            try fm.copyItem(at: src, to: dir.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(at: dir) }

    /// SchemaV1 must be byte-for-byte the old models, or the migration plan can't recognise old stores.
    func testSchemaV1MatchesOldStore() throws {
        let meta = try NSPersistentStoreCoordinator.metadataForPersistentStore(type: .sqlite, at: store)
        let v1 = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: SchemaV1.models))
        XCTAssertTrue(v1.isConfiguration(withName: nil, compatibleWithStoreMetadata: meta))
        let v2 = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: SchemaV2.models))
        XCTAssertFalse(v2.isConfiguration(withName: nil, compatibleWithStoreMetadata: meta), "V2 must differ, or no migration runs")
        let v3 = try XCTUnwrap(NSManagedObjectModel.makeManagedObjectModel(for: SchemaV3.models))
        XCTAssertFalse(v3.isConfiguration(withName: nil, compatibleWithStoreMetadata: meta))
        XCTAssertNotEqual(v2.entityVersionHashesByName["Person"], v3.entityVersionHashesByName["Person"], "V3 must differ from V2")
    }

    func testOldStoreOpensWithEverythingIntact() throws {
        let ctx = ModelContext(try makeContainer(at: store))
        let people = try ctx.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.id)]))
        XCTAssertEqual(people.map(\.id), ["fx-a", "fx-b", "fx-c"])
        XCTAssertEqual(people.map(\.name), ["Alice Fixture", "Bob Fixture", "Cleo Fixture"])
        XCTAssertEqual(people.map(\.context), ["social", "work", "family"])
        XCTAssertEqual(people.map(\.closeness), [3, 1, 2])
        // one-way link: A knows B, B lists nobody
        XCTAssertEqual(people.map(\.knows), [["fx-b"], [], ["fx-a", "fx-b"]])
        XCTAssertEqual(people.map(\.mutualNotes), [["fx-b": "Introduced us at a dinner"], ["none": "Introduced us at a dinner"], ["fx-a": "Introduced us at a dinner"]])
        for p in people {
            let first = p.firstName
            XCTAssertEqual(p.alsoContext, "community")
            XCTAssertEqual(p.profession, "Designer @ Kiln")
            XCTAssertEqual(p.story, "\(p.name) grew up by the sea. Loves trail running.")
            XCTAssertEqual(p.tags, ["running", "design"])
            XCTAssertEqual(p.from, Place(city: "Lisbon", lat: 38.72, lng: -9.14, hood: "Alfama", context: nil))
            XCTAssertEqual(p.met, Place(city: "Brooklyn", lat: 40.68, lng: -73.94, hood: "Bed-Stuy", context: "Run club"))
            XCTAssertEqual(p.livesNow, Place(city: "New York", lat: 40.71, lng: -74.0, hood: "Dumbo", context: nil))
            XCTAssertEqual(p.lifeStage, "college")
            XCTAssertEqual(p.lastContacted, "2026-10-05")

            let moments = p.moments.sorted { $0.id < $1.id }
            XCTAssertEqual(moments.map(\.id), ["\(p.id)-m1", "\(p.id)-m2", "\(p.id)-m3"])
            XCTAssertEqual(moments.map(\.date), ["2026-04-02", "2026-09-12", "2026-10-05"])
            XCTAssertEqual(moments.map(\.title), ["Met at run club", "Coffee", "Dinner"])
            XCTAssertEqual(moments.map(\.text), ["Met \(first) at run club.", "Grabbed coffee and talked about marathons.", "Dinner at her place."])
            XCTAssertEqual(moments.map(\.transcript), ["Hi, I met \(first) at the run club today.", nil, nil])
            XCTAssertEqual(moments.map(\.seconds), [42, nil, nil])
            XCTAssertEqual(moments.map(\.firstMeeting), [true, false, false])
            XCTAssertTrue(moments.allSatisfy { $0.person === p })

            XCTAssertEqual(p.orderedTodos.map(\.id), ["\(p.id)-t1", "\(p.id)-t2"])
            XCTAssertEqual(p.orderedTodos.map(\.text), ["Send the running route", "Plan a coffee"])
            XCTAssertEqual(p.orderedTodos.map(\.done), [true, false])
            XCTAssertEqual(p.orderedTodos.map(\.order), [0, 1])
            XCTAssertTrue(p.todos.allSatisfy { $0.person === p })

            // new in V2: defaults
            XCTAssertNil(p.updatedAt); XCTAssertNil(p.remindEveryDays)
            XCTAssertFalse(p.metDateUnknown); XCTAssertEqual(p.removedItemIds, []); XCTAssertEqual(p.keyDates.count, 0)
            XCTAssertEqual(p.weakKnows, [], "every old link stays a known one")
        }
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Moment>()), 9)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Todo>()), 6)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<KeyDate>()), 0)
    }

    /// A store written by SchemaV2 (before weakKnows) opens in V3 with all links known and nothing lost.
    func testV2StoreMigratesToV3() throws {
        let url = dir.appendingPathComponent("v2.store")
        do {
            let schema = Schema(versionedSchema: SchemaV2.self)
            let c = try ModelContainer(for: schema, migrationPlan: nil, configurations: [ModelConfiguration(schema: schema, url: url)])
            let ctx = ModelContext(c), pl = Place(city: "X", lat: 0, lng: 0)
            for (id, knows) in [("a", ["b"]), ("b", ["a"])] {
                let p = SchemaV2.Person(id: id, name: "N \(id)", context: "social", alsoContext: nil, profession: "J", story: "S", tags: ["t"],
                                        from: pl, met: pl, livesNow: pl, lifeStage: nil, lastContacted: "2026-01-01", knows: knows, mutualNotes: [:], closeness: 1)
                ctx.insert(p); p.remindEveryDays = 7
                p.moments.append(SchemaV2.Moment(id: "\(id)-m", date: "2026-01-01", title: "T"))
            }
            try ctx.save()
        }
        let ctx = ModelContext(try PeeplStore.container(url: url))
        let ps = try ctx.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.id)]))
        XCTAssertEqual(ps.map(\.knows), [["b"], ["a"]]); XCTAssertEqual(ps.map(\.weakKnows), [[], []])
        XCTAssertEqual(ps.map(\.remindEveryDays), [7, 7]); XCTAssertEqual(ps.map { $0.moments.count }, [1, 1])
    }

    func testReopeningChangesNothing() throws {
        let first = try dump()
        XCTAssertFalse(first.isEmpty)
        XCTAssertEqual(try dump(), first)
        XCTAssertEqual(try dump(), first)
    }

    /// New fields and KeyDate save and reload on the migrated store; KeyDates go with their person.
    func testNewFieldsPersistAfterMigration() throws {
        let when = Date(timeIntervalSince1970: 1_790_000_000)
        do {
            let ctx = ModelContext(try makeContainer(at: store))
            let a = try XCTUnwrap(ctx.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == "fx-a" })).first)
            a.updatedAt = when; a.remindEveryDays = 0; a.metDateUnknown = true; a.removedItemIds = ["fx-a-m9"]; a.weakKnows = ["fx-b"]
            a.keyDates.append(KeyDate(id: "kd1", label: "Birthday", month: 2, day: 29))
            try ctx.save()
        }
        let ctx = ModelContext(try makeContainer(at: store))
        let a = try XCTUnwrap(ctx.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == "fx-a" })).first)
        XCTAssertEqual(a.updatedAt, when); XCTAssertEqual(a.remindEveryDays, 0); XCTAssertTrue(a.metDateUnknown)
        XCTAssertEqual(a.removedItemIds, ["fx-a-m9"]); XCTAssertEqual(a.weakKnows, ["fx-b"])
        let kd = try XCTUnwrap(a.keyDates.first)
        XCTAssertEqual([kd.label, "\(kd.month)/\(kd.day)"], ["Birthday", "2/29"]); XCTAssertNil(kd.year); XCTAssertTrue(kd.person === a)
        ctx.delete(a); try ctx.save()
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<KeyDate>()), 0)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 2)
    }

    /// Opens the store fresh and prints every stored value in a fixed order.
    private func dump() throws -> String {
        let ctx = ModelContext(try makeContainer(at: store))
        return try ctx.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.id)])).map { p in
            let person = [p.id, p.name, p.context, "\(p.alsoContext as Any)", p.profession, p.story, "\(p.tags)", "\(p.from)", "\(p.met)", "\(p.livesNow)",
                          "\(p.lifeStage as Any)", p.lastContacted, "\(p.knows)", "\(p.mutualNotes.sorted { $0.key < $1.key })", "\(p.closeness as Any)",
                          "\(p.updatedAt as Any)", "\(p.remindEveryDays as Any)", "\(p.metDateUnknown)", "\(p.removedItemIds)", "\(p.keyDates.count)"]
            let moments = p.moments.sorted { $0.id < $1.id }.map { "\($0.id)|\($0.date)|\($0.title)|\($0.text as Any)|\($0.transcript as Any)|\($0.seconds as Any)|\($0.firstMeeting)" }
            let todos = p.orderedTodos.map { "\($0.id)|\($0.text)|\($0.done)|\($0.order)" }
            return (person + moments + todos).joined(separator: "\n")
        }.joined(separator: "\n--\n")
    }
}
