import XCTest
import SwiftData
@testable import Peepl

/// Writes the frozen "old app" fixtures (store + v1 backup). Opt-in:
/// TEST_RUNNER_PEEPL_RUN_FIXTURES=1 TEST_RUNNER_PEEPL_FIXTURE_OUT=/abs/path/ios/PeeplTests/Fixtures xcodebuild test ... -only-testing:PeeplTests/FixtureGeneratorTests
final class FixtureGeneratorTests: XCTestCase {
    func testGenerate() throws {
        let env = ProcessInfo.processInfo.environment
        try XCTSkipUnless(env["PEEPL_RUN_FIXTURES"] == "1", "set TEST_RUNNER_PEEPL_RUN_FIXTURES=1 to regenerate fixtures")
        let out = URL(fileURLWithPath: try XCTUnwrap(env["PEEPL_FIXTURE_OUT"]), isDirectory: true)
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("fixgen-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("fixture.store")

        var container: ModelContainer? = try makeContainer(at: url)
        let ctx = ModelContext(container!)
        let place = { (c: String, lat: Double, lng: Double, hood: String?, met: String?) in Place(city: c, lat: lat, lng: lng, hood: hood, context: met) }
        func person(_ id: String, _ name: String, _ ctxName: String, knows: [String], closeness: Int?) -> Person {
            Person(id: id, name: name, context: ctxName, alsoContext: "community", profession: "Designer @ Kiln", story: "\(name) grew up by the sea. Loves trail running.",
                   tags: ["running", "design"], from: place("Lisbon", 38.72, -9.14, "Alfama", nil), met: place("Brooklyn", 40.68, -73.94, "Bed-Stuy", "Run club"),
                   livesNow: place("New York", 40.71, -74.0, "Dumbo", nil), lifeStage: "college", lastContacted: "2026-10-05", knows: knows,
                   mutualNotes: [knows.first ?? "none": "Introduced us at a dinner"], closeness: closeness)
        }
        let a = person("fx-a", "Alice Fixture", "social", knows: ["fx-b"], closeness: 3)
        let b = person("fx-b", "Bob Fixture", "work", knows: [], closeness: 1)   // A knows B, B does not list A
        let c = person("fx-c", "Cleo Fixture", "family", knows: ["fx-a", "fx-b"], closeness: 2)
        [a, b, c].forEach(ctx.insert)
        for p in [a, b, c] {
            p.moments = [
                Moment(id: "\(p.id)-m1", date: "2026-04-02", title: "Met at run club", text: "Met \(p.firstName) at run club.", transcript: "Hi, I met \(p.firstName) at the run club today.", seconds: 42, firstMeeting: true),
                Moment(id: "\(p.id)-m2", date: "2026-09-12", title: "Coffee", text: "Grabbed coffee and talked about marathons."),
                Moment(id: "\(p.id)-m3", date: "2026-10-05", title: "Dinner", text: "Dinner at her place.")]
            p.todos = [Todo(id: "\(p.id)-t1", text: "Send the running route", done: true, order: 0), Todo(id: "\(p.id)-t2", text: "Plan a coffee", done: false, order: 1)]
        }
        try ctx.save()
        let people = try ctx.fetch(FetchDescriptor<Person>())
        let backup = try BackupFile.export(people: people)
        container = nil

        try fm.createDirectory(at: out, withIntermediateDirectories: true)
        var copied: [String] = []
        for ext in ["", "-wal", "-shm"] {
            let src = URL(fileURLWithPath: url.path + ext)
            guard fm.fileExists(atPath: src.path) else { continue }
            let dst = out.appendingPathComponent("fixture.store" + ext)
            try? fm.removeItem(at: dst)
            try fm.copyItem(at: src, to: dst); copied.append("fixture.store" + ext)
        }
        let bdst = out.appendingPathComponent("backup-v1.json")
        try? fm.removeItem(at: bdst)
        try fm.copyItem(at: backup, to: bdst)
        print("FIXTURES COPIED: \(copied)")
    }
}
