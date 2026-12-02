import XCTest
import SwiftData
import SwiftUI
@testable import Peepl

/// Timing probes for PERF-AUDIT.md. They print "PERF name: ms" lines (Simulator numbers, not a phone) and assert only loose ceilings.
@MainActor
final class PerfTests: XCTestCase {
    func time(_ name: String, runs: Int = 5, _ body: () -> Void) -> Double {
        body() // warm up
        var best = Double.infinity
        for _ in 0..<runs { let t = CFAbsoluteTimeGetCurrent(); body(); best = min(best, (CFAbsoluteTimeGetCurrent() - t) * 1000) }
        print(String(format: "PERF %@: %.3f ms", name, best))
        return best
    }

    func people() throws -> [Person] {
        let context = ModelContext(try makeContainer())
        Seed.loadSamples(context)
        return try context.fetch(FetchDescriptor<Person>(sortBy: [SortDescriptor(\.name)]))
    }

    func testConnectionsListWork() throws {
        let all = try people()
        let today = Capture.today()
        _ = time("Nudges.due x1 (\(all.count) people)") { _ = Nudges.due(all, today: today, snoozed: [:]) }
        // ConnectionsView read `dueIds` (a computed property over Nudges.due) once per row
        _ = time("dueIds per row, old pattern", runs: 1) { for _ in all { _ = Set(Nudges.due(all, today: today, snoozed: [:]).map(\.id)) } }
        _ = time("Blobs.blob+Avatar colors x\(all.count)") { for p in all { _ = Blobs.blob(for: p.id).soft.map { Color(hex: $0) } } }
        _ = time("subtitle x\(all.count)") { for p in all { _ = p.subtitle } }
    }

    func testMindmapWork() throws {
        let all = try people()
        _ = time("auraDepth x\(all.count)") { for p in all { _ = MindmapMath.auraDepth(closeness: p.closeness, lastContacted: p.lastContacted) } }
        let m = MindmapModel()
        let size = CGSize(width: 393, height: 852)
        func sync() {
            m.sync(ids: all.map(\.id), pairs: MindmapMath.links(all.map { ($0.id, $0.knows) }),
                   scores: all.map { ($0.id, max(1, $0.moments.count) + MindmapMath.auraDepth(closeness: $0.closeness, lastContacted: $0.lastContacted)) },
                   initials: Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0.initials) }),
                   groupKeys: Dictionary(uniqueKeysWithValues: all.map { ($0.id, GroupKeys(city: $0.livesNow.city, met: $0.met.city, job: $0.profession)) }),
                   weak: Set(all.flatMap { p in p.weakKnows.map { MindmapMath.pairKey(p.id, $0) } }))
        }
        _ = time("MindmapModel.sync first build", runs: 1, sync)
        _ = time("MindmapModel.sync unchanged (what every onChange costs)", sync)
        var t = 0.0
        let c = CFAbsoluteTimeGetCurrent()
        var worst = 0.0
        for i in 0..<400 { let f = CFAbsoluteTimeGetCurrent(); m.frame(now: Double(i) / 60, size: size); worst = max(worst, (CFAbsoluteTimeGetCurrent() - f) * 1000); t = Double(i) }
        print(String(format: "PERF layout frames: avg %.3f ms, worst %.3f ms (settled=%@)", (CFAbsoluteTimeGetCurrent() - c) * 1000 / (t + 1), worst, "\(m.settled)"))
        var now = 100.0
        _ = time("frame() settled + 200 drawnPosition") { now += 1.0 / 60; m.frame(now: now, size: size); for i in m.graph.nodes.indices { _ = m.drawnPosition(i, size: size) } }
        m.touchMoved(CGPoint(x: 200, y: 400), size: size)
        m.touchMoved(CGPoint(x: 260, y: 430), size: size)
        _ = time("frame() while panning") { now += 1.0 / 60; m.pan(3, 1); m.frame(now: now, size: size) }
    }
}

extension PerfTests {
    func testDaysSinceMatchesCalendar() {
        let f = Capture.dayFormatter, cal = Calendar.current
        var d = f.date(from: "1999-12-25")!
        for _ in 0..<12000 {
            let n = cal.date(byAdding: .day, value: 1, to: d)!
            XCTAssertEqual(Nudges.daysSince(f.string(from: d), today: f.string(from: n)), 1)
            XCTAssertEqual(Nudges.daysSince(f.string(from: d), today: f.string(from: d)), 0)
            d = n
        }
        XCTAssertNil(Nudges.daysSince("2026-02-30", today: "2026-03-01"))
        XCTAssertNil(Nudges.daysSince("2026-2", today: "2026-03-01"))
        XCTAssertEqual(Nudges.daysSince("2024-02-28", today: "2024-03-01"), 2)
        XCTAssertEqual(Nudges.daysSince("2026-03-01T10:00", today: "2026-03-11"), 10) // only the first 10 characters count
    }
}

extension PerfTests {
    /// What the Add box does per keystroke (NameNote body + parse) with 200 people saved.
    func testAddKeystrokeWork() throws {
        let all = try people()
        let named: [any Named] = all
        let note = "Met Sam Rivera at a pickleball meetup in Brooklyn last night. He's a product designer at Kiln, grew up in Austin and now lives in Queens. Studied at Vanderbilt University. Loves trail running and wants to train for a half marathon. Owe him an intro to Maya Chen. Great energy, want to catch up over coffee soon."
        _ = time("NameFixes.outlines (400-char note, 200 people)") { _ = NameFixes.outlines(note, people: named) }
        _ = time("Capture.parsePerson (same note)") { _ = Capture.parsePerson(note, people: named) }
        _ = time("PersonInfo.init x200 (Find: people.map(PersonInfo.init))") { _ = all.map(PersonInfo.init) }
    }
}
