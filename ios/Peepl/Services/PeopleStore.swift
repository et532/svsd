import Foundation
import SwiftData

enum PeopleStore {
    /// Manual "talked today" marks (person id -> day), outside the store like the snooze.
    static let marksKey = "peepl.talkedMarks"
    static func talkedMarks() -> [String: String] { UserDefaults.standard.dictionary(forKey: marksKey) as? [String: String] ?? [:] }
    private static func setTalkedMark(_ id: String, _ day: String?) {
        var all = talkedMarks(); all[id] = day; UserDefaults.standard.set(all, forKey: marksKey)
    }

    /// The day a (maybe partial) date counts as contact: "yyyy-MM" is that month's last day, "yyyy" Dec 31, never after `today`.
    /// Not `Capture.padDate`, which picks mid-period for sorting.
    static func contactDay(_ date: String, today: String = Capture.today()) -> String {
        var day = String(date.prefix(10))
        if date.count == 4 { day = date + "-12-31" }
        let p = date.split(separator: "-").compactMap { Int($0) }
        let cal = Calendar(identifier: .gregorian)
        if date.count == 7, p.count == 2, let start = cal.date(from: DateComponents(year: p[0], month: p[1], day: 1)),
           let days = cal.range(of: .day, in: .month, for: start) { day = "\(date)-\(days.count)" }
        return min(day, today)
    }

    /// Every change to "last talked" goes through here. Someone who reads as dateless is flagged first (only them, only now),
    /// so the new day can't turn into their "Met" date.
    private static func setLastContact(_ p: Person, _ day: String) {
        if MetDate.isDateless(p) { p.metDateUnknown = true }
        p.lastContacted = day
    }

    /// "Last talked" only moves forward here, and the snooze clears only when it does.
    private static func moveLastContact(_ p: Person, to day: String) {
        if day > p.lastContacted { setLastContact(p, day); Nudges.clearSnooze(p.id) }
    }

    /// Everyone with this name, ignoring case and accents.
    static func matches(name: String?, in context: ModelContext) -> [Person] {
        let fold = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil) }
        guard let w = name.map(fold), !w.isEmpty else { return [] }
        return ((try? context.fetch(FetchDescriptor<Person>())) ?? []).filter { fold($0.name) == w }
    }

    /// Always makes a new person (two people may share a name; AddView asks first via `matches`). Mutuals are written both ways.
    @discardableResult
    static func createPerson(_ draft: Draft, note: String, in context: ModelContext, mutualOf: String? = nil) -> Person {
        let all = (try? context.fetch(FetchDescriptor<Person>())) ?? []
        let name = draft.name?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? "New person"
        let taken = Set(all.map(\.id))
        var id = Capture.slug(name)
        while taken.contains(id) { id = "\(Capture.slug(name))-\(Capture.uid())" }
        let today = Capture.today()
        let metDate = Capture.parseMetDate(note, today: Date())
        setTalkedMark(id, nil) // ids are reused after a delete
        var met = Capture.place(nil, fallback: "New York")
        met.context = draft.met ?? "Somewhere"
        let person = Person(
            id: id, name: name, context: draft.context ?? "unsorted", alsoContext: nil,
            profession: Capture.professionOf(draft), story: note.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: Capture.tagsOf(draft, known: all.flatMap(\.tags)), from: Capture.place(draft.from, fallback: "Unknown"), met: met,
            livesNow: Capture.place(draft.lives, fallback: "Unknown"), lifeStage: Capture.parseLifeStage(note),
            lastContacted: metDate.map { contactDay($0, today: today) } ?? today,
            knows: [], mutualNotes: [:], closeness: 1)
        person.updatedAt = Date()
        person.gender = Capture.parseGender(note).rawValue
        person.metDateUnknown = person.lifeStage != nil && metDate == nil // the first moment's "today" is not when you met
        context.insert(person)
        for text in Capture.todosOf(draft) { person.addTodo(id: Capture.uid(), text: text) }
        person.moments.append(Moment(
            id: Capture.uid(), date: metDate ?? today, title: draft.met.map { "Met at \($0)" } ?? "First meeting",
            transcript: note.trimmingCharacters(in: .whitespacesAndNewlines), firstMeeting: true))
        let mutuals = draft.knowsIds + (mutualOf.map { [$0] } ?? [])
        for other in all where mutuals.contains(other.id) { link(person, other) }
        try? context.save()
        return person
    }

    /// A partner only mentioned in `person`'s note ("girlfriend named Christina"): a small profile, linked both ways as a WEAK mutual.
    /// Nil when the note names nobody, or you already have someone by that name (then nothing is linked or changed).
    @discardableResult
    static func createPartner(of person: Person, note: String, in context: ModelContext) -> Person? {
        guard let name = Capture.partnerName(note), name.lowercased() != person.name.lowercased(), matches(name: name, in: context).isEmpty else { return nil }
        let partner = createPerson(Draft(name: name, context: person.context), note: "\(name) is \(person.firstName)'s partner. \(Capture.notMetYet)", in: context)
        link(person, partner)
        person.weakKnows.append(partner.id); partner.weakKnows.append(person.id)
        try? context.save()
        return partner
    }

    /// A note about someone you already have: it becomes a moment dated today (plus any to-do and interest tag) and,
    /// from a profile's mutual Add, a link.
    @discardableResult
    static func addNote(_ draft: Draft, note: String, to person: Person, in context: ModelContext, mutualOf: String? = nil) -> Moment {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let moment = Moment(id: Capture.uid(), date: Capture.today(), title: Capture.parseMoment(text).what ?? "New moment", transcript: text)
        person.moments.append(moment)
        moveLastContact(person, to: moment.date)
        for t in Capture.todosOf(draft) { person.addTodo(id: Capture.uid(), text: t) }
        if let tag = Capture.interest(draft.remember) { addTag(tag, to: person, in: context) }
        if let mutualOf, let other = ((try? context.fetch(FetchDescriptor<Person>())) ?? []).first(where: { $0.id == mutualOf }) { link(person, other) }
        person.updatedAt = Date()
        try? context.save()
        return moment
    }

    /// Both directions; stamps updatedAt only on a side that changed.
    static func link(_ a: Person, _ b: Person) {
        guard a.id != b.id else { return }
        if !a.knows.contains(b.id) { a.knows.append(b.id); a.updatedAt = Date() }
        if !b.knows.contains(a.id) { b.knows.append(a.id); b.updatedAt = Date() }
    }

    /// Links two existing people (both directions) and saves.
    static func linkMutual(_ a: Person, _ b: Person, in context: ModelContext) { link(a, b); try? context.save() }

    /// Removes the link both ways, with each side's note about the other, and saves.
    static func unlinkMutual(_ a: Person, _ b: Person, in context: ModelContext) {
        for (x, y) in [(a, b), (b, a)] {
            x.knows.removeAll { $0 == y.id }; x.weakKnows.removeAll { $0 == y.id }; x.mutualNotes[y.id] = nil; x.updatedAt = Date()
        }
        try? context.save()
    }

    /// Makes every existing `knows` link two-way. Idempotent; does not touch updatedAt (it is not a user edit).
    @discardableResult
    static func repairLinks(in context: ModelContext, save: Bool = true) -> Int {
        let all = (try? context.fetch(FetchDescriptor<Person>())) ?? []
        let byId = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var fixed = 0
        for p in all { for id in p.knows {
            if let o = byId[id], o.id != p.id, !o.knows.contains(p.id) { o.knows.append(p.id); fixed += 1 }
        } }
        if fixed > 0, save { try? context.save() }
        return fixed
    }

    /// Rewrites "met at" values saved as a time clause ("2023 when you were ... at Vanderbilt") to just the place.
    @discardableResult
    static func repairMetPlaces(in context: ModelContext) -> Int {
        var fixed = 0
        for p in (try? context.fetch(FetchDescriptor<Person>())) ?? [] {
            guard let old = p.met.context, Capture.isTimedMet(old) else { continue }
            let place = Capture.metPlace(old) ?? Capture.parsePerson(p.story, people: []).met
            p.met.context = place ?? "Somewhere"
            for m in p.moments where m.firstMeeting == true && m.title == "Met at \(old)" { m.title = place.map { "Met at \($0)" } ?? "First meeting" }
            p.updatedAt = Date()
            fixed += 1
        }
        if fixed > 0 { try? context.save() }
        return fixed
    }

    /// Web addMoment: moment (dated by the note's first sentence, else today), follow-up to-do, closeness +1 (max 3).
    /// lastContacted only moves forward, and the snooze clears only when it does.
    @discardableResult
    static func addMoment(to person: Person, note: String, in context: ModelContext) -> Moment {
        let draft = Capture.parseMoment(note)
        let date = Capture.parseMomentDate(note, today: Date()) ?? Capture.today()
        let moment = Moment(id: Capture.uid(), date: date, title: draft.what ?? "New moment",
                            transcript: note.trimmingCharacters(in: .whitespacesAndNewlines))
        person.moments.append(moment)
        if let f = draft.follow { person.addTodo(id: Capture.uid(), text: f) }
        moveLastContact(person, to: date)
        person.closeness = min(3, (person.closeness ?? 1) + 1)
        person.updatedAt = Date()
        try? context.save()
        return moment
    }

    /// The saved toast: "New moment saved" today; otherwise "... for yesterday" / "... for Nov 3" (with the year when it isn't this year).
    static func savedToast(_ m: Moment) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard m.date != Capture.today(), let d = f.date(from: m.date) else { return "New moment saved" }
        if Calendar.current.isDateInYesterday(d) { return "New moment saved for yesterday" }
        f.dateFormat = Calendar.current.isDate(d, equalTo: Date(), toGranularity: .year) ? "MMM d" : "MMM d, yyyy"
        return "New moment saved for " + f.string(from: d)
    }

    /// "Talked today": resets the clock (closeness unchanged), remembers the mark and clears any snooze.
    static func talkedToday(_ person: Person, in context: ModelContext) {
        setLastContact(person, Capture.today())
        setTalkedMark(person.id, person.lastContacted)
        Nudges.clearSnooze(person.id)
        person.updatedAt = Date()
        try? context.save()
    }

    /// Adds a tag (lowercased) unless the person has it. Returns whether it was added.
    @discardableResult
    static func addTag(_ tag: String, to person: Person, in context: ModelContext) -> Bool {
        guard !person.tags.contains(where: { $0.caseInsensitiveCompare(tag) == .orderedSame }) else { return false }
        person.tags.append(tag)
        person.updatedAt = Date()
        try? context.save()
        return true
    }

    static func addTodo(_ text: String, to person: Person, in context: ModelContext) {
        person.addTodo(id: Capture.uid(), text: text)
        person.updatedAt = Date()
        try? context.save()
    }

    static func setTodo(_ todo: Todo, of person: Person, done: Bool, in context: ModelContext) {
        todo.done = done
        person.updatedAt = Date()
        try? context.save()
    }

    static func removeTag(_ tag: String, from person: Person, in context: ModelContext) {
        person.tags.removeAll { $0 == tag }
        person.updatedAt = Date()
        try? context.save()
    }

    static func editTodo(_ todo: Todo, of person: Person, text: String, in context: ModelContext) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        todo.text = t
        person.updatedAt = Date()
        try? context.save()
    }

    static func deleteTodo(_ todo: Todo, of person: Person, in context: ModelContext) {
        person.removedItemIds.append(todo.id)
        context.delete(todo)
        person.updatedAt = Date()
        try? context.save()
    }

    /// The first-meeting moment can be edited but never deleted.
    static func canDelete(_ m: Moment) -> Bool { !m.firstMeeting }

    /// Only if the moment being removed or re-dated is the one that set "last talked" (`was` is its contact day):
    /// it becomes the later of the newest remaining moment and the manual mark. With neither, it stays.
    private static func recalcLastContact(_ p: Person, was: String) {
        guard p.lastContacted == was else { return }
        let days = p.moments.map(\.date) + [talkedMarks()[p.id]].compactMap { $0 }
        if let newest = days.map({ contactDay($0) }).max() { setLastContact(p, newest) }
    }

    /// An empty title keeps the old one. Editing the first meeting's date makes the date known.
    static func editMoment(_ m: Moment, of p: Person, title: String, note: String, date: String, in context: ModelContext) {
        let old = m.date
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines), n = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { m.title = t }
        if m.transcript != nil { m.transcript = n.isEmpty ? nil : n } else { m.text = n.isEmpty ? nil : n }
        m.date = date
        if m.firstMeeting, date != old { p.metDateUnknown = false; p.lifeStage = nil } // a known date wins over the life stage
        if date != old {
            let was = contactDay(old), now = contactDay(date)
            if now > was { moveLastContact(p, to: now) }
            recalcLastContact(p, was: was) // no-op if the line above moved it
        }
        p.updatedAt = Date()
        try? context.save()
    }

    @discardableResult
    static func deleteMoment(_ m: Moment, of p: Person, in context: ModelContext) -> Bool {
        guard canDelete(m) else { return false }
        let old = m.date
        p.removedItemIds.append(m.id)
        p.moments.removeAll { $0.id == m.id }
        context.delete(m)
        recalcLastContact(p, was: contactDay(old))
        p.updatedAt = Date()
        try? context.save()
        return true
    }

    /// The Edit screen's fields. A blank job / place is stored as "Unknown" / empty like a new person's.
    struct Edits: Equatable {
        var name: String, job: String, from: String, met: String, lives: String, story: String, closeness: Int?, gender: Gender
        init(_ p: Person) {
            name = p.name; job = p.profession == "Unknown" ? "" : p.profession; from = p.from.city == "Unknown" ? "" : p.from.city
            met = p.met.context ?? p.met.city; lives = p.livesNow.city == "Unknown" ? "" : p.livesNow.city
            story = p.story; closeness = p.closeness; gender = Gender(rawValue: p.gender) ?? .other
        }
    }

    /// Saves an edit, writing only the fields that differ from `Edits(p)` (an untouched "Unknown" job or untrimmed story stays).
    /// The id never changes; a Place is rebuilt (new coordinates) only when its city text changed.
    static func edit(_ p: Person, _ e: Edits, in context: ModelContext) {
        let t = { (s: String) in s.trimmingCharacters(in: .whitespacesAndNewlines) }
        let old = Edits(p)
        if e.name != old.name, !t(e.name).isEmpty { p.name = t(e.name) }
        if e.job != old.job { p.profession = t(e.job) }
        if e.from != old.from, t(e.from) != old.from { p.from = Capture.place(t(e.from), fallback: "Unknown") }
        if e.lives != old.lives, t(e.lives) != old.lives { p.livesNow = Capture.place(t(e.lives), fallback: "Unknown") }
        if e.met != old.met, t(e.met) != old.met { p.met.context = t(e.met).isEmpty ? nil : t(e.met) }
        if e.story != old.story { p.story = t(e.story) }
        if e.closeness != old.closeness { p.closeness = e.closeness }
        if e.gender != old.gender { p.gender = e.gender.rawValue }
        p.updatedAt = Date()
        try? context.save()
    }

    static func setCloseness(_ value: Int, of person: Person, in context: ModelContext) {
        person.closeness = value
        person.updatedAt = Date()
        try? context.save()
    }

    /// How often to remind: nil = auto (30 / 60 / 120 days by closeness), 0 = never, else every N days.
    static func setRemind(_ days: Int?, of person: Person, in context: ModelContext) {
        person.remindEveryDays = days
        person.updatedAt = Date()
        try? context.save()
    }

    /// Adds a key date, or changes `existing`. Returns false if month / day is not a real day (the year is ignored; 29 Feb is fine).
    @discardableResult
    static func saveKeyDate(_ existing: KeyDate?, of person: Person, label: String, month: Int, day: Int, year: Int?, in context: ModelContext) -> Bool {
        let l = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !l.isEmpty, KeyDates.nextOccurrence(month: month, day: day, from: Date()) != nil else { return false }
        // 29 Feb with a non-leap birth year is not a real date (round trip through the calendar)
        if let year, month == 2, day == 29, Calendar.current.date(from: DateComponents(year: year, month: 2, day: 29)).map({ Calendar.current.component(.day, from: $0) }) != 29 { return false }
        if let k = existing { k.label = l; k.month = month; k.day = day; k.year = year }
        else { person.keyDates.append(KeyDate(id: Capture.uid(), label: l, month: month, day: day, year: year)) }
        person.updatedAt = Date()
        try? context.save()
        return true
    }

    /// Like `deleteTodo`: the id goes in `removedItemIds` so a merge restore does not bring it back.
    static func deleteKeyDate(_ k: KeyDate, of person: Person, in context: ModelContext) {
        person.removedItemIds.append(k.id)
        context.delete(k)
        person.updatedAt = Date()
        try? context.save()
    }

    /// Deletes people with their moments and to-dos (cascade), and the links other people have to them.
    /// What other people's mutual notes say about `id` (person id -> note), kept so an undone delete can put them back.
    static func notesAbout(_ id: String, in everyone: [Person]) -> [String: String] {
        Dictionary(uniqueKeysWithValues: everyone.compactMap { o in o.mutualNotes[id].map { (o.id, $0) } })
    }

    /// Undo of `delete`: re-adds the snapshot (moments, to-dos, links both ways) and the notes others had about them.
    static func undoDelete(_ snapshot: BackupFile, notes: [String: String], in context: ModelContext) {
        try? snapshot.restore(into: context, mode: .merge)
        repairLinks(in: context, save: false)
        if let id = snapshot.people.first?.id {
            for o in (try? context.fetch(FetchDescriptor<Person>())) ?? [] { if let note = notes[o.id] { o.mutualNotes[id] = note } }
        }
        try? context.save()
    }

    static func delete(_ gone: [Person], in context: ModelContext) {
        let ids = Set(gone.map(\.id))
        for p in (try? context.fetch(FetchDescriptor<Person>())) ?? [] where !ids.contains(p.id) {
            if p.knows.contains(where: ids.contains) { p.knows.removeAll(where: ids.contains) }
            p.weakKnows.removeAll(where: ids.contains)
            if p.mutualNotes.keys.contains(where: ids.contains) { p.mutualNotes = p.mutualNotes.filter { !ids.contains($0.key) } }
        }
        gone.forEach(context.delete)
        ids.forEach(PhotoStore.remove)
        try? context.save()
    }
}

private extension String { var nonEmpty: String? { isEmpty ? nil : self } }
