import XCTest
import SwiftData
@testable import Peepl

/// Frozen data from the old app must still load. Regenerate only on purpose (FixtureGeneratorTests).
final class FixtureTests: XCTestCase {
    private func fixture(_ name: String) throws -> URL {
        let b = Bundle(for: FixtureTests.self)
        return try XCTUnwrap(b.url(forResource: name, withExtension: nil, subdirectory: "Fixtures") ?? b.url(forResource: name, withExtension: nil), "missing fixture \(name)")
    }

    private func check(_ ctx: ModelContext) throws {
        let people = try ctx.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.id)]))
        XCTAssertEqual(people.map(\.id), ["fx-a", "fx-b", "fx-c"])
        let a = people[0], b = people[1], c = people[2]
        XCTAssertEqual([a.closeness, b.closeness, c.closeness], [3, 1, 2])
        XCTAssertEqual(a.knows, ["fx-b"]); XCTAssertEqual(b.knows, []); XCTAssertEqual(c.knows, ["fx-a", "fx-b"])
        XCTAssertEqual(a.tags, ["running", "design"])
        XCTAssertEqual(a.alsoContext, "community"); XCTAssertEqual(a.lifeStage, "college"); XCTAssertEqual(a.mutualNotes, ["fx-b": "Introduced us at a dinner"])
        XCTAssertEqual(a.met.context, "Run club"); XCTAssertEqual(a.from.city, "Lisbon"); XCTAssertEqual(a.livesNow.hood, "Dumbo")
        for p in people {
            XCTAssertEqual(p.moments.count, 3)
            let first = try XCTUnwrap(p.moments.first { $0.firstMeeting })
            XCTAssertEqual(first.seconds, 42); XCTAssertNotNil(first.transcript)
            XCTAssertEqual(p.orderedTodos.map(\.done), [true, false])
        }
    }

    func testStoreLoads() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("fixtest-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        for ext in ["", "-wal", "-shm"] {
            guard let src = try? fixture("fixture.store" + ext) else { continue }
            try fm.copyItem(at: src, to: dir.appendingPathComponent("fixture.store" + ext))
        }
        let container = try makeContainer(at: dir.appendingPathComponent("fixture.store"))
        try check(ModelContext(container))
    }

    func testBackupV1Restores() throws {
        let file = try BackupFile.read(Data(contentsOf: fixture("backup-v1.json")))
        let ctx = ModelContext(try makeContainer())
        try file.restore(into: ctx, mode: .replace)
        try check(ctx)
    }
}
