import Foundation
import SwiftData
import SwiftUI

/// One JSON file with everyone, their moments and to-dos, and the saved name fixes. The web's exportBackup / importBackup.
struct BackupFile: Codable {
    struct T: Codable { var id: String; var text: String; var done: Bool; var order: Int? }
    struct M: Codable { var id: String; var date: String; var title: String; var text: String?; var transcript: String?; var seconds: Int?; var firstMeeting: Bool }
    struct K: Codable { var id: String; var label: String; var month: Int; var day: Int; var year: Int? }
    struct P: Codable {
        var id, name, context: String; var alsoContext: String?; var profession, story: String; var tags: [String]
        var from, met, livesNow: Place; var lifeStage: String?; var lastContacted: String; var knows: [String]
        var mutualNotes: [String: String]; var closeness: Int?; var todos: [T]; var moments: [M]
        // version 2; optional so version 1 files still decode
        var updatedAt: String?; var remindEveryDays: Int?; var metDateUnknown: Bool?; var removedItemIds: [String]?; var keyDates: [K]?
        var weakKnows: [String]? // version 2 too: older files have none, so every link is a known one
        var gender: String? // older files have none: "other"
        var photo: String? // base64 JPEG of their own picture, when they have one
    }
    struct Counts: Codable { var people: Int; var moments: Int }
    static let currentVersion = 2
    /// updatedAt as ISO 8601 with milliseconds; reading also takes plain seconds (hand-made files).
    static func isoString(_ d: Date) -> String { let f = ISO8601DateFormatter(); f.formatOptions.insert(.withFractionalSeconds); return f.string(from: d) }
    static func isoDate(_ s: String) -> Date? {
        let f = ISO8601DateFormatter(); f.formatOptions.insert(.withFractionalSeconds)
        return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
    }
    var version = BackupFile.currentVersion
    var exportedAt: String?  // optional so old files still decode
    var counts: Counts?
    var people: [P] = []
    var nameFixes: [String: String] = [:]

    init(people: [Person]) {
        self.people = people.map { p in
            P(id: p.id, name: p.name, context: p.context, alsoContext: p.alsoContext, profession: p.profession, story: p.story, tags: p.tags,
              from: p.from, met: p.met, livesNow: p.livesNow, lifeStage: p.lifeStage, lastContacted: p.lastContacted, knows: p.knows,
              mutualNotes: p.mutualNotes, closeness: p.closeness,
              todos: p.todos.map { T(id: $0.id, text: $0.text, done: $0.done, order: $0.order) },
              moments: p.moments.map { M(id: $0.id, date: $0.date, title: $0.title, text: $0.text, transcript: $0.transcript, seconds: $0.seconds, firstMeeting: $0.firstMeeting) },
              updatedAt: p.updatedAt.map(Self.isoString), remindEveryDays: p.remindEveryDays, metDateUnknown: p.metDateUnknown,
              removedItemIds: p.removedItemIds, keyDates: p.keyDates.map { K(id: $0.id, label: $0.label, month: $0.month, day: $0.day, year: $0.year) },
              weakKnows: p.weakKnows, gender: p.gender, photo: PhotoStore.data(p.id)?.base64EncodedString())
        }
        exportedAt = ISO8601DateFormatter().string(from: Date())
        counts = Counts(people: self.people.count, moments: self.people.reduce(0) { $0 + $1.moments.count })
        nameFixes = NameFixes.store.dictionary(forKey: NameFixes.key) as? [String: String] ?? [:]
    }

    enum Mode { case merge, replace }
    struct Failure: LocalizedError { var errorDescription: String? }
    struct Result { var added = 0, updated = 0, total = 0 }

    /// Decode and check the WHOLE file; throws before anything on the phone is touched.
    static func read(_ data: Data) throws -> BackupFile {
        struct V: Codable { var version: Int? }
        guard let v = try? JSONDecoder().decode(V.self, from: data), let n = v.version else { throw Failure(errorDescription: "That isn't a Peepl backup file.") }
        if n > currentVersion { throw Failure(errorDescription: "This backup was made by a newer version of Peepl. Update the app to restore it.") }
        guard let f = try? JSONDecoder().decode(BackupFile.self, from: data) else { throw Failure(errorDescription: "That backup file is damaged.") }
        let ids = f.people.map(\.id)
        let inner = f.people.flatMap { p in p.todos.map(\.id) + p.moments.map(\.id) + (p.keyDates ?? []).map(\.id) }
        guard !ids.contains(""), Set(ids).count == ids.count, !inner.contains(""), Set(inner).count == inner.count else {
            throw Failure(errorDescription: "That backup file is damaged (repeated or empty ids).")
        }
        guard f.people.allSatisfy({ p in (p.updatedAt.map { isoDate($0) != nil } ?? true) && (p.keyDates ?? []).allSatisfy { (1...12).contains($0.month) && (1...31).contains($0.day) } }) else {
            throw Failure(errorDescription: "That backup file is damaged (bad dates).")
        }
        return f
    }

    /// The temp file `export` writes: `Peepl backup YYYY-MM-DD.json`.
    static func exportURL(_ now: Date = Date()) -> URL {
        let day = DateFormatter(); day.locale = Locale(identifier: "en_US_POSIX"); day.dateFormat = "yyyy-MM-dd"
        return FileManager.default.temporaryDirectory.appendingPathComponent("Peepl backup \(day.string(from: now)).json")
    }

    /// Write the temp file, then re-read and validate it before it is shared. A file that fails the check is removed.
    static func export(people: [Person]) throws -> URL {
        let file = BackupFile(people: people)
        let enc = JSONEncoder(); enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let url = exportURL()
        try enc.encode(file).write(to: url, options: .atomic)
        do {
            guard try read(Data(contentsOf: url)).people.count == people.count else { throw Failure(errorDescription: "The backup didn't check out.") }
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
        return url
    }

    private static func moment(_ x: M) -> Moment { Moment(id: x.id, date: x.date, title: x.title, text: x.text, transcript: x.transcript, seconds: x.seconds, firstMeeting: x.firstMeeting) }
    private static func keyDate(_ x: K) -> KeyDate { KeyDate(id: x.id, label: x.label, month: x.month, day: x.day, year: x.year) }

    /// The phone's person becomes the file's, minus any item whose id is in `removed` (which becomes their removedItemIds).
    private static func fill(_ p: Person, from d: P, removed: [String], context: ModelContext) {
        p.name = d.name; p.context = d.context; p.alsoContext = d.alsoContext; p.profession = d.profession; p.story = d.story; p.tags = d.tags
        p.from = d.from; p.met = d.met; p.livesNow = d.livesNow; p.lifeStage = d.lifeStage; p.lastContacted = d.lastContacted
        p.knows = d.knows; p.mutualNotes = d.mutualNotes; p.closeness = d.closeness
        p.updatedAt = d.updatedAt.flatMap(isoDate); p.remindEveryDays = d.remindEveryDays; p.metDateUnknown = d.metDateUnknown ?? false
        p.removedItemIds = removed; p.weakKnows = d.weakKnows ?? []; p.gender = Gender(rawValue: d.gender ?? "")?.rawValue ?? "other"
        if let b64 = d.photo, let jpg = Data(base64Encoded: b64), let img = PhotoStore.store(jpg, id: p.id) { let id = p.id; Task { @MainActor in Blobs.registry.photos[id] = img } }
        let gone = Set(removed)
        Array(p.todos).forEach(context.delete); Array(p.moments).forEach(context.delete); Array(p.keyDates).forEach(context.delete)
        p.todos = d.todos.enumerated().filter { !gone.contains($1.id) }.map { Todo(id: $1.id, text: $1.text, done: $1.done, order: $1.order ?? $0) }
        p.moments = d.moments.filter { !gone.contains($0.id) }.map(moment)
        p.keyDates = (d.keyDates ?? []).filter { !gone.contains($0.id) }.map(keyDate)
    }

    /// Merge: is the file's copy of this person the newer one? updatedAt on both sides decides; a side with one beats a side
    /// without; with neither, the newer lastContacted, then more moments, else the phone's.
    static func fileIsNewer(_ d: P, than p: Person) -> Bool {
        switch (d.updatedAt.flatMap(isoDate), p.updatedAt) {
        case let (f?, m?): return f > m
        case (_?, nil): return true
        case (nil, _?): return false
        case (nil, nil): return d.lastContacted > p.lastContacted || (d.lastContacted == p.lastContacted && d.moments.count > p.moments.count)
        }
    }

    /// Merge adds new ids and keeps the newer copy on a clash (`fileIsNewer`); never deletes, and never brings back an item id
    /// either side has in removedItemIds (both lists are kept). Replace makes the phone match the file. One save at the end; any throw rolls everything back.
    @discardableResult
    func restore(into context: ModelContext, mode: Mode) throws -> Result {
        var r = Result(total: people.count)
        do {
            let mine = Dictionary(uniqueKeysWithValues: try context.fetch(FetchDescriptor<Person>()).map { ($0.id, $0) })
            for d in people {
                guard let p = mine[d.id] else {
                    let n = Person(id: d.id, name: d.name, context: d.context, alsoContext: d.alsoContext, profession: d.profession, story: d.story, tags: d.tags,
                                   from: d.from, met: d.met, livesNow: d.livesNow, lifeStage: d.lifeStage, lastContacted: d.lastContacted, knows: d.knows,
                                   mutualNotes: d.mutualNotes, closeness: d.closeness)
                    context.insert(n); Self.fill(n, from: d, removed: d.removedItemIds ?? [], context: context); r.added += 1; continue
                }
                if mode == .replace { Self.fill(p, from: d, removed: d.removedItemIds ?? [], context: context); r.updated += 1; continue }
                var removed = p.removedItemIds
                // Merge never deletes from the phone, so ids of items the phone still holds are not adopted
                let held = Set(p.moments.map(\.id)).union(p.todos.map(\.id)).union(p.keyDates.map(\.id))
                for id in d.removedItemIds ?? [] where !removed.contains(id) && !held.contains(id) { removed.append(id) }
                if Self.fileIsNewer(d, than: p) { Self.fill(p, from: d, removed: removed, context: context); r.updated += 1; continue }
                let skip = Set(removed).union(p.moments.map(\.id)).union(p.todos.map(\.id)).union(p.keyDates.map(\.id))
                let m = d.moments.filter { !skip.contains($0.id) }, t = d.todos.filter { !skip.contains($0.id) }, k = (d.keyDates ?? []).filter { !skip.contains($0.id) }
                for x in m { p.moments.append(Self.moment(x)) }
                for x in t { p.todos.append(Todo(id: x.id, text: x.text, done: x.done, order: (p.todos.map(\.order).max() ?? -1) + 1)) }
                for x in k { p.keyDates.append(Self.keyDate(x)) }
                if removed != p.removedItemIds { p.removedItemIds = removed }
                if !m.isEmpty || !t.isEmpty || !k.isEmpty { r.updated += 1 }
            }
            if mode == .replace {
                let keep = Set(people.map(\.id))
                for p in mine.values where !keep.contains(p.id) { context.delete(p) }
            }
            try context.save()
        } catch { context.rollback(); throw error }
        let have = NameFixes.store.dictionary(forKey: NameFixes.key) as? [String: String] ?? [:]
        NameFixes.store.set(mode == .replace ? nameFixes : nameFixes.merging(have) { _, mine in mine }, forKey: NameFixes.key)
        return r
    }
}

/// Shared by Settings and the empty list: pick a file, check it, ask Merge / Replace, apply, say what happened.
struct BackupImporter: ViewModifier {
    @Binding var isPresented: Bool
    var onRestored: (() -> Void)?
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @State private var pending: BackupFile?
    @State private var mine = 0

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPresented, allowedContentTypes: [.json]) { result in
                do {
                    guard case .success(let url) = result, url.startAccessingSecurityScopedResource() else { throw BackupFile.Failure(errorDescription: "Couldn't read that file.") }
                    defer { url.stopAccessingSecurityScopedResource() }
                    let f = try BackupFile.read(Data(contentsOf: url))
                    mine = (try? context.fetchCount(FetchDescriptor<Person>())) ?? 0
                    pending = f
                } catch { nav.say(error.localizedDescription) }
            }
            .confirmationDialog("Restore from backup", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), titleVisibility: .visible) {
                Button("Merge") { run(.merge) }
                Button("Replace everything", role: .destructive) { run(.replace) }
                Button("Cancel", role: .cancel) {}
            } message: { Text("File has \(pending?.people.count ?? 0) people, this phone has \(mine).") }
    }

    private func run(_ mode: BackupFile.Mode) {
        guard let f = pending else { return }
        do {
            let r = try f.restore(into: context, mode: mode)
            PeopleStore.repairLinks(in: context) // restore() itself stays faithful to the file
            nav.say(mode == .replace ? "Restored \(r.total) people" : "Merged: \(r.added) added, \(r.updated) updated")
            onRestored?()
        } catch { nav.say("Couldn't restore: \(error.localizedDescription)") }
        pending = nil
    }
}

extension View { func backupImporter(isPresented: Binding<Bool>, onRestored: (() -> Void)? = nil) -> some View { modifier(BackupImporter(isPresented: isPresented, onRestored: onRestored)) } }

/// System share sheet (Mail, AirDrop, Files) for the backup file.
struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [url], applicationActivities: nil) }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
extension URL: @retroactive Identifiable { public var id: String { absoluteString } }

/// When to nudge "Back up your people?" and the little state behind it. All dates are ISO strings in UserDefaults.
enum BackupReminder {
    static var store = UserDefaults.standard
    static let text = "Back up your people? Settings, then Back up."
    private static let iso = ISO8601DateFormatter()
    private static func date(_ k: String) -> Date? { store.string(forKey: k).flatMap(iso.date) }

    /// 10+ more people than at the last backup, or 30+ days since it; at most once per 7 days; never with nobody.
    static func due(now: Date, lastBackupAt: Date, baselineCount: Int, count: Int, lastReminderAt: Date?) -> Bool {
        guard count > 0 else { return false }
        if let r = lastReminderAt, now.timeIntervalSince(r) < 7 * 86400 { return false }
        return count - baselineCount >= 10 || now.timeIntervalSince(lastBackupAt) >= 30 * 86400
    }

    static func recordBackup(count: Int, now: Date = Date()) {
        store.set(iso.string(from: now), forKey: "lastBackupAt"); store.set(count, forKey: "backupBaselineCount")
    }

    /// Count `count` people as already known (sample people just loaded), without calling it a backup.
    static func resetBaseline(count: Int) { store.set(count, forKey: "backupBaselineCount") }

    /// Call once at launch after the list has loaded. A fresh install counts from its first launch, so it isn't nagged at once.
    static func shouldRemind(count: Int, now: Date = Date()) -> Bool {
        if store.object(forKey: "backupBaselineCount") == nil { store.set(count, forKey: "backupBaselineCount") }
        if date("firstLaunchAt") == nil { store.set(iso.string(from: now), forKey: "firstLaunchAt") }
        let yes = due(now: now, lastBackupAt: date("lastBackupAt") ?? date("firstLaunchAt") ?? now,
                      baselineCount: store.integer(forKey: "backupBaselineCount"), count: count, lastReminderAt: date("lastBackupReminderAt"))
        if yes { store.set(iso.string(from: now), forKey: "lastBackupReminderAt") }
        return yes
    }

    /// The share sheet is closed: the temp copy is no longer needed.
    static func cleanup(_ url: URL?) { if let url { try? FileManager.default.removeItem(at: url) } }
}
