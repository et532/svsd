import XCTest
import SwiftData
@testable import Peepl

@MainActor
final class PeopleStoreTests: XCTestCase {
    let note = "Met Sam Rivera at a pickleball meetup, designer at Kiln, loves trail running"

    func make(_ ctx: ModelContext) -> Person {
        PeopleStore.createPerson(Capture.parsePerson(note, people: []), note: note, in: ctx)
    }

    func testSubtitleDropsWhatANewPersonLacks() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        XCTAssertFalse(p.subtitle.contains("Unknown"))
        p.profession = "Unknown"; p.livesNow.city = ""
        p.from.city = "Unknown"; p.met.context = nil; p.met.city = "Unknown"
        XCTAssertEqual(p.subtitle, "")
        p.from.city = "Arizona"; XCTAssertEqual(p.subtitle, "From Arizona") // no job or city: where they are from
        p.from.city = "Unknown"; p.met.city = "Vanderbilt"; XCTAssertEqual(p.subtitle, "Met at Vanderbilt")
        p.profession = "Designer"; XCTAssertEqual(p.subtitle, "Designer")
        p.livesNow.city = "Queens"; XCTAssertEqual(p.subtitle, "Designer · Queens")
    }

    func testCreatePerson() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        XCTAssertEqual(p.name, "Sam Rivera")
        XCTAssertEqual(p.profession, "Designer @ Kiln")
        XCTAssertEqual(p.met.context, "pickleball meetup")
        XCTAssertEqual(p.tags, ["Trail Running"]) // interests only, not the job or where you met
        XCTAssertEqual(p.todos.map(\.text), []) // an interest is a tag, not a to-do
        XCTAssertEqual(p.moments.count, 1)
        XCTAssertTrue(p.moments[0].firstMeeting)
        XCTAssertEqual(p.moments[0].title, "Met at pickleball meetup")
    }

    func testPersistsAcrossRelaunch() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("peepl-\(UUID().uuidString).store")
        defer { for s in ["", "-shm", "-wal"] { try? FileManager.default.removeItem(atPath: url.path + s) } }
        do {
            let c = try makeContainer(at: url)
            let ctx = ModelContext(c)
            PeopleStore.addTodo("Send the trail map", to: make(ctx), in: ctx)
        }
        let ctx = ModelContext(try makeContainer(at: url))
        let all = try ctx.fetch(FetchDescriptor<Person>())
        let sam = try XCTUnwrap(all.first { $0.name == "Sam Rivera" })
        XCTAssertEqual(sam.todos.map(\.text), ["Send the trail map"])
        XCTAssertTrue(sam.tags.contains("Trail Running"))
        XCTAssertEqual(sam.moments.map(\.title), ["Met at pickleball meetup"])
    }

    /// Changed on purpose (FEATURES-PLAN phase 2A): the store no longer reuses a name, two people may share one.
    func testSameNameTwiceMakesTwoPeople() throws {
        let ctx = ModelContext(try makeContainer())
        _ = make(ctx)
        _ = make(ctx)
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 2)
        XCTAssertEqual(PeopleStore.matches(name: "  sam RIVERA ", in: ctx).count, 2)
    }

    func testMatchesIgnoresCaseAndAccents() throws {
        let ctx = ModelContext(try makeContainer())
        let n = "Met José Álvarez at a book club"
        _ = PeopleStore.createPerson(Capture.parsePerson(n, people: []), note: n, in: ctx)
        XCTAssertEqual(PeopleStore.matches(name: "jose alvarez", in: ctx).count, 1)
        XCTAssertEqual(PeopleStore.matches(name: "Jose Alvarez Jr", in: ctx).count, 0)
        XCTAssertEqual(PeopleStore.matches(name: nil, in: ctx).count, 0)
    }

    func testAddNoteToExistingMovesLastContactedAndLinks() throws {
        let ctx = ModelContext(try makeContainer())
        let sam = make(ctx)
        sam.lastContacted = "2026-01-05"
        let lena = PeopleStore.createPerson(Capture.parsePerson("Met Lena Ortiz at a book club", people: []), note: "Met Lena Ortiz at a book club", in: ctx)
        let n = "Met Sam Rivera again at the climbing gym. Need to send him the trail map."
        let d = Capture.parsePerson(n, people: [])
        let before = sam.moments.count
        PeopleStore.addNote(d, note: n, to: sam, in: ctx, mutualOf: lena.id)
        XCTAssertEqual(sam.moments.count, before + 1)
        XCTAssertEqual(sam.moments.filter(\.firstMeeting).count, 1)
        XCTAssertEqual(sam.lastContacted, Capture.today())
        XCTAssertNotNil(sam.updatedAt)
        XCTAssertEqual(sam.knows, [lena.id]); XCTAssertEqual(lena.knows, [sam.id])
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Person>()), 2)
    }

    func testNoteMutualsAreWrittenBothWays() throws {
        let ctx = ModelContext(try makeContainer())
        let sam = make(ctx)
        let n = "Met Lena Ortiz at a book club, she knows Sam Rivera"
        let d = Capture.parsePerson(n, people: [sam])
        XCTAssertEqual(d.knowsIds, [sam.id])
        let lena = PeopleStore.createPerson(d, note: n, in: ctx)
        XCTAssertEqual(sam.knows, [lena.id]); XCTAssertEqual(lena.knows, [sam.id])
    }

    func testRepairMakesLinksTwoWayWithoutStampingAndIsIdempotent() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("repair-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let b = Bundle(for: PeopleStoreTests.self)
        for ext in ["", "-wal", "-shm"] {
            guard let src = b.url(forResource: "fixture.store" + ext, withExtension: nil, subdirectory: "Fixtures") ?? b.url(forResource: "fixture.store" + ext, withExtension: nil) else { continue }
            try fm.copyItem(at: src, to: dir.appendingPathComponent("fixture.store" + ext))
        }
        let ctx = ModelContext(try makeContainer(at: dir.appendingPathComponent("fixture.store")))
        let stamps = Dictionary(uniqueKeysWithValues: try ctx.fetch(FetchDescriptor<Person>()).map { ($0.id, $0.updatedAt) })
        XCTAssertGreaterThan(PeopleStore.repairLinks(in: ctx), 0)
        let byId = Dictionary(uniqueKeysWithValues: try ctx.fetch(FetchDescriptor<Person>()).map { ($0.id, $0) })
        for p in byId.values { for id in p.knows { XCTAssertTrue(byId[id]?.knows.contains(p.id) ?? true, "\(id) -> \(p.id)") } }
        XCTAssertTrue(byId["fx-b"]!.knows.contains("fx-a"))
        XCTAssertEqual(PeopleStore.repairLinks(in: ctx), 0)
        for p in byId.values { XCTAssertEqual(p.updatedAt, stamps[p.id]!) }
    }

    func testAddMoment() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        let m = PeopleStore.addMoment(to: p, note: "Caught up with Sam over coffee. Need to send him the trail map.", in: ctx)
        XCTAssertEqual(m.title, "Caught up with Sam over coffee")
        XCTAssertTrue(p.todos.contains { $0.text == "Need to send him the trail map" })
        XCTAssertEqual(p.closeness, 2)
        XCTAssertEqual(p.lastContacted, Capture.today())
        XCTAssertEqual(p.moments.count, 2)
    }

    func testMutualOfLinksBothWays() throws {
        let ctx = ModelContext(try makeContainer())
        let sam = make(ctx)
        let n = "Met Lena Ortiz at a book club"
        let lena = PeopleStore.createPerson(Capture.parsePerson(n, people: []), note: n, in: ctx, mutualOf: sam.id)
        XCTAssertEqual(lena.knows, [sam.id])
        XCTAssertEqual(sam.knows, [lena.id])
    }

    func testDeletePersonTakesTheirThingsAndEveryLinkToThem() throws {
        let ctx = ModelContext(try makeContainer())
        let sam = make(ctx)
        PeopleStore.addMoment(to: sam, note: "Caught up with Sam. Need to send him the map.", in: ctx)
        let noteB = "Met Bea Ortiz at a book club, editor at Kiln"
        let bea = PeopleStore.createPerson(Capture.parsePerson(noteB, people: []), note: noteB, in: ctx, mutualOf: sam.id)
        bea.mutualNotes[sam.id] = "from the pickleball meetup"
        XCTAssertEqual(bea.knows, [sam.id]); XCTAssertEqual(sam.knows, [bea.id])

        PeopleStore.delete([sam], in: ctx)
        XCTAssertEqual(try ctx.fetch(FetchDescriptor<Person>()).map(\.name), ["Bea Ortiz"])
        XCTAssertEqual(bea.knows, []); XCTAssertEqual(bea.mutualNotes, [:])
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Moment>()), 1) // only Bea's first meeting
        XCTAssertEqual(try ctx.fetchCount(FetchDescriptor<Todo>()), 0)
    }

    func testUndoDeleteBringsBackTheirThingsLinksAndNotes() throws {
        let ctx = ModelContext(try makeContainer())
        let sam = make(ctx)
        PeopleStore.addMoment(to: sam, note: "Caught up with Sam. Need to send him the map.", in: ctx)
        let noteB = "Met Bea Ortiz at a book club, editor at Kiln"
        let bea = PeopleStore.createPerson(Capture.parsePerson(noteB, people: []), note: noteB, in: ctx, mutualOf: sam.id)
        bea.mutualNotes[sam.id] = "from the pickleball meetup"
        let (moments, todos) = (sam.moments.count, sam.todos.count)
        let snapshot = BackupFile(people: [sam]), notes = PeopleStore.notesAbout(sam.id, in: [sam, bea])

        PeopleStore.delete([sam], in: ctx)
        PeopleStore.undoDelete(snapshot, notes: notes, in: ctx)

        let back = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Person>()).first { $0.id == snapshot.people[0].id })
        XCTAssertEqual(back.moments.count, moments); XCTAssertEqual(back.todos.count, todos)
        XCTAssertEqual(back.knows, [bea.id]); XCTAssertEqual(bea.knows, [back.id])
        XCTAssertEqual(bea.mutualNotes[back.id], "from the pickleball meetup")
    }

    func testNewTodoSortsLastEvenWithEarlierId() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        p.addTodo(id: "mmm", text: "first")
        p.addTodo(id: "zzz", text: "second")
        p.addTodo(id: "aaa", text: "third") // id sorts before the others; order must win
        XCTAssertEqual(p.orderedTodos.map(\.text), ["first", "second", "third"])
    }

    func testOldBackupWithoutOrderKeepsFileOrder() throws {
        let json = #"{"version":1,"people":[{"id":"p1","name":"A B","context":"x","profession":"","story":"","tags":[],"from":{"city":"","lat":0,"lng":0},"met":{"city":"","lat":0,"lng":0},"livesNow":{"city":"","lat":0,"lng":0},"lastContacted":"2026-01-01","knows":[],"mutualNotes":{},"todos":[{"id":"z","text":"one","done":false},{"id":"a","text":"two","done":false}],"moments":[]}],"nameFixes":{}}"#
        let file = try JSONDecoder().decode(BackupFile.self, from: Data(json.utf8))
        let ctx = ModelContext(try makeContainer())
        try file.restore(into: ctx, mode: .replace)
        let p = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Person>()).first)
        XCTAssertEqual(p.orderedTodos.map(\.text), ["one", "two"])
    }

    func testPastMeetingSetsFirstMomentDate() throws {
        let ctx = ModelContext(try makeContainer())
        let n = "Met Sam Rivera three years ago at a pickleball meetup"
        let p = PeopleStore.createPerson(Capture.parsePerson(n, people: []), note: n, in: ctx)
        let year = Calendar.current.component(.year, from: Date()) - 3
        XCTAssertEqual(p.moments.first(where: \.firstMeeting)?.date, "\(year)")
        XCTAssertEqual(p.lastContacted, "\(year)-12-31")
        XCTAssertEqual(MetDate.label(for: p), "Met \(year)")
    }

    func testLifeStageShowsOnlyWithoutADate() throws {
        let ctx = ModelContext(try makeContainer())
        let n = "Met Pat Lowe in college, designer at Kiln"
        let p = PeopleStore.createPerson(Capture.parsePerson(n, people: []), note: n, in: ctx)
        XCTAssertEqual(p.lifeStage, "college")
        XCTAssertEqual(MetDate.label(for: p), "Met in college")
        // sample-style person: college life stage but a dated first moment keeps the date
        p.metDateUnknown = false
        p.lastContacted = "2026-10-01"
        p.moments.first(where: \.firstMeeting)?.date = "2014-09-01"
        XCTAssertEqual(MetDate.label(for: p), "Met Sep 2014")
        // plain note: date label
        let q = make(ctx)
        XCTAssertEqual(MetDate.label(for: q), MetDate.label(Capture.today(), lifeStage: nil))
    }

    func testEveryChangeSetsUpdatedAt() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        XCTAssertNotNil(p.updatedAt)
        func stale() { p.updatedAt = .distantPast }
        stale(); XCTAssertTrue(PeopleStore.addTag("newtag", to: p, in: ctx)); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
        stale(); XCTAssertFalse(PeopleStore.addTag("newtag", to: p, in: ctx)); XCTAssertEqual(p.updatedAt, .distantPast)
        stale(); PeopleStore.addTodo("Send intro", to: p, in: ctx); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
        let t = p.todos.first { $0.text == "Send intro" }!
        stale(); PeopleStore.setTodo(t, of: p, done: true, in: ctx); XCTAssertTrue(t.done); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
        stale(); PeopleStore.setCloseness(2, of: p, in: ctx); XCTAssertEqual(p.closeness, 2); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
        stale(); PeopleStore.addMoment(to: p, note: "Grabbed coffee", in: ctx); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
        stale(); PeopleStore.talkedToday(p, in: ctx); XCTAssertGreaterThan(p.updatedAt!, .distantPast)
    }

    func testMutualLinkSetsUpdatedAtOnBoth() throws {
        let ctx = ModelContext(try makeContainer())
        let a = make(ctx)
        a.updatedAt = .distantPast
        let b = PeopleStore.createPerson(Capture.parsePerson("Met Lee Wong at a book club", people: []), note: "Met Lee Wong at a book club", in: ctx, mutualOf: a.id)
        XCTAssertGreaterThan(a.updatedAt!, .distantPast)
        XCTAssertNotNil(b.updatedAt)
    }

    func testEditWritesOnlyTheChangedFields() throws {
        let ctx = ModelContext(try makeContainer())
        let p = make(ctx)
        p.name = " Sam Rivera "; p.profession = "Unknown"; p.story = "A story.\n"; p.from = Place(city: "Austin ", lat: 1, lng: 2)
        var e = PeopleStore.Edits(p)
        e.lives = "London"; PeopleStore.edit(p, e, in: ctx)
        XCTAssertEqual(p.livesNow.city, "London")
        XCTAssertEqual([p.name, p.profession, p.story, p.from.city], [" Sam Rivera ", "Unknown", "A story.\n", "Austin "])
        XCTAssertEqual(p.from.lat, 1)
        e = PeopleStore.Edits(p)
        e.name = " Sam Rivers "; e.job = " Artist "; e.story = " New story "; PeopleStore.edit(p, e, in: ctx)
        XCTAssertEqual([p.name, p.profession, p.story], ["Sam Rivers", "Artist", "New story"], "a changed field is still trimmed")
    }

    func testEditPersistsAndKeepsUnchangedPlaces() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("peepl-\(UUID().uuidString).store")
        var ctx = ModelContext(try makeContainer(at: url))
        let p = make(ctx); let id = p.id
        p.livesNow = Place(city: "Queens", lat: 1, lng: 2) // stand-in coordinates: an unchanged city must keep them
        var e = PeopleStore.Edits(p)
        e.name = "Sam Rivers"; e.job = "Artist"; e.story = "New story"; e.closeness = 3
        PeopleStore.edit(p, e, in: ctx)
        XCTAssertEqual([p.livesNow.lat, p.livesNow.lng], [1, 2])
        XCTAssertEqual(p.id, id)
        e.lives = "London"; PeopleStore.edit(p, e, in: ctx)
        XCTAssertEqual(p.livesNow.city, "London"); XCTAssertNotEqual(p.livesNow.lat, 1)
        e.name = "  "; PeopleStore.edit(p, e, in: ctx)
        XCTAssertEqual(p.name, "Sam Rivers", "a blank name is not saved")
        ctx = ModelContext(try makeContainer(at: url))
        let q = try XCTUnwrap(try ctx.fetch(FetchDescriptor<Person>()).first { $0.id == id })
        XCTAssertEqual([q.name, q.profession, q.story, q.livesNow.city], ["Sam Rivers", "Artist", "New story", "London"])
        XCTAssertEqual(q.closeness, 3)
    }
}
