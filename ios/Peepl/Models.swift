import Foundation
import SwiftData

struct Place: Codable, Hashable {
    var city: String
    var lat: Double
    var lng: Double
    var hood: String?
    var context: String? // only used for where you met
}

// MARK: - Schema versions
// Stores made before versioning (up to 2026-11-25) have no version tag; SwiftData matches them to SchemaV1 by model hash,
// so SchemaV1 must stay an exact copy of those models. Never edit it; add a SchemaV3 and a stage instead.

enum SchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }
    static var models: [any PersistentModel.Type] { [Person.self, Moment.self, Todo.self] }

    @Model final class Todo {
        @Attribute(.unique) var id: String
        var text: String
        var done: Bool
        var person: Person?
        var order: Int = 0
        init(id: String, text: String, done: Bool = false, order: Int = 0) { self.id = id; self.text = text; self.done = done; self.order = order }
    }

    @Model final class Moment {
        @Attribute(.unique) var id: String
        var date: String
        var title: String
        var text: String?
        var transcript: String?
        var seconds: Int?
        var firstMeeting: Bool
        var person: Person?
        init(id: String, date: String, title: String, text: String? = nil, transcript: String? = nil, seconds: Int? = nil, firstMeeting: Bool = false) {
            self.id = id; self.date = date; self.title = title; self.text = text
            self.transcript = transcript; self.seconds = seconds; self.firstMeeting = firstMeeting
        }
    }

    @Model final class Person {
        @Attribute(.unique) var id: String
        var name: String
        var context: String
        var alsoContext: String?
        var profession: String
        var story: String
        var tags: [String]
        var from: Place
        var met: Place
        var livesNow: Place
        var lifeStage: String?
        var lastContacted: String
        var knows: [String]
        var mutualNotes: [String: String]
        var closeness: Int?
        @Relationship(deleteRule: .cascade, inverse: \Todo.person) var todos: [Todo] = []
        @Relationship(deleteRule: .cascade, inverse: \Moment.person) var moments: [Moment] = []

        init(id: String, name: String, context: String, alsoContext: String?, profession: String, story: String, tags: [String],
             from: Place, met: Place, livesNow: Place, lifeStage: String?, lastContacted: String, knows: [String],
             mutualNotes: [String: String], closeness: Int?) {
            self.id = id; self.name = name; self.context = context; self.alsoContext = alsoContext
            self.profession = profession; self.story = story; self.tags = tags
            self.from = from; self.met = met; self.livesNow = livesNow; self.lifeStage = lifeStage
            self.lastContacted = lastContacted; self.knows = knows; self.mutualNotes = mutualNotes; self.closeness = closeness
        }
    }
}

/// V1 -> V2 only adds optional / defaulted fields and the KeyDate model.
enum SchemaV2: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(2, 0, 0) }
    static var models: [any PersistentModel.Type] { [Person.self, Moment.self, Todo.self, KeyDate.self] }
}

/// V2 -> V3 adds Person.weakKnows (default empty, so every existing link stays a known one). Frozen: see the copy below.
enum SchemaV3: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(3, 0, 0) }
    static var models: [any PersistentModel.Type] { [Person.self, Moment.self, Todo.self, KeyDate.self] }
}

/// Current models. V3 -> V4 adds Person.gender ("male" | "female" | "other", default "other"), which picks the avatar's blob pool.
enum SchemaV4: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(4, 0, 0) }
    static var models: [any PersistentModel.Type] { [Person.self, Moment.self, Todo.self, KeyDate.self] }
}

enum PeeplMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self, SchemaV3.self, SchemaV4.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self), .lightweight(fromVersion: SchemaV2.self, toVersion: SchemaV3.self), .lightweight(fromVersion: SchemaV3.self, toVersion: SchemaV4.self)] }
}

typealias Person = SchemaV4.Person
typealias Moment = SchemaV4.Moment
typealias Todo = SchemaV4.Todo
typealias KeyDate = SchemaV4.KeyDate

enum PeeplStore {
    /// The one way to open the store, for the app and the tests. Never deletes or recreates a store that fails to open.
    static func container(url: URL? = nil, inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(versionedSchema: SchemaV4.self)
        let config = inMemory ? ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            : url.map { ModelConfiguration(schema: schema, url: $0) } ?? ModelConfiguration(schema: schema)
        return try ModelContainer(for: schema, migrationPlan: PeeplMigrationPlan.self, configurations: [config])
    }
}

/// Frozen copy of the V2 models (before weakKnows). Never edit.
extension SchemaV2 {
    @Model final class Todo {
        @Attribute(.unique) var id: String
        var text: String
        var done: Bool
        var person: Person?
        var order: Int = 0 // relationships are unordered; display sorts by (order, id)
        init(id: String, text: String, done: Bool = false, order: Int = 0) { self.id = id; self.text = text; self.done = done; self.order = order }
    }

    @Model final class Moment {
        @Attribute(.unique) var id: String
        var date: String // ISO day
        var title: String
        var text: String?
        var transcript: String?
        var seconds: Int?
        var firstMeeting: Bool
        var person: Person?
        init(id: String, date: String, title: String, text: String? = nil, transcript: String? = nil, seconds: Int? = nil, firstMeeting: Bool = false) {
            self.id = id; self.date = date; self.title = title; self.text = text
            self.transcript = transcript; self.seconds = seconds; self.firstMeeting = firstMeeting
        }
    }

    @Model final class Person {
        @Attribute(.unique) var id: String
        var name: String
        var context: String // work | social | community | family | unsorted
        var alsoContext: String?
        var profession: String
        var story: String
        var tags: [String]
        var from: Place
        var met: Place
        var livesNow: Place
        var lifeStage: String?
        var lastContacted: String
        var knows: [String]
        var mutualNotes: [String: String]
        var closeness: Int?
        var updatedAt: Date?
        var remindEveryDays: Int? // nil = auto (30 / 60 / 120 days), 0 = never
        var metDateUnknown: Bool = false
        var removedItemIds: [String] = [] // deleted moment / to-do / tag ids, so a backup merge never brings them back
        @Relationship(deleteRule: .cascade, inverse: \KeyDate.person) var keyDates: [KeyDate] = []
        @Relationship(deleteRule: .cascade, inverse: \Todo.person) var todos: [Todo] = []
        @Relationship(deleteRule: .cascade, inverse: \Moment.person) var moments: [Moment] = []

        init(id: String, name: String, context: String, alsoContext: String?, profession: String, story: String, tags: [String],
             from: Place, met: Place, livesNow: Place, lifeStage: String?, lastContacted: String, knows: [String],
             mutualNotes: [String: String], closeness: Int?) {
            self.id = id; self.name = name; self.context = context; self.alsoContext = alsoContext
            self.profession = profession; self.story = story; self.tags = tags
            self.from = from; self.met = met; self.livesNow = livesNow; self.lifeStage = lifeStage
            self.lastContacted = lastContacted; self.knows = knows; self.mutualNotes = mutualNotes; self.closeness = closeness
        }
    }

    @Model final class KeyDate {
        @Attribute(.unique) var id: String
        var label: String
        var month: Int
        var day: Int
        var year: Int?
        var person: Person?
        init(id: String, label: String, month: Int, day: Int, year: Int? = nil) { self.id = id; self.label = label; self.month = month; self.day = day; self.year = year }
    }
}

/// Frozen copy of the V3 models (before gender). Never edit.
extension SchemaV3 {
    @Model final class Todo {
        @Attribute(.unique) var id: String
        var text: String
        var done: Bool
        var person: Person?
        var order: Int = 0 // relationships are unordered; display sorts by (order, id)
        init(id: String, text: String, done: Bool = false, order: Int = 0) { self.id = id; self.text = text; self.done = done; self.order = order }
    }

    @Model final class Moment {
        @Attribute(.unique) var id: String
        var date: String // ISO day
        var title: String
        var text: String?
        var transcript: String?
        var seconds: Int?
        var firstMeeting: Bool
        var person: Person?
        init(id: String, date: String, title: String, text: String? = nil, transcript: String? = nil, seconds: Int? = nil, firstMeeting: Bool = false) {
            self.id = id; self.date = date; self.title = title; self.text = text
            self.transcript = transcript; self.seconds = seconds; self.firstMeeting = firstMeeting
        }
    }

    @Model final class Person {
        @Attribute(.unique) var id: String
        var name: String
        var context: String // work | social | community | family | unsorted
        var alsoContext: String?
        var profession: String
        var story: String
        var tags: [String]
        var from: Place
        var met: Place
        var livesNow: Place
        var lifeStage: String?
        var lastContacted: String
        var knows: [String]
        var mutualNotes: [String: String]
        var closeness: Int?
        var updatedAt: Date?
        var remindEveryDays: Int? // nil = auto (30 / 60 / 120 days), 0 = never
        var metDateUnknown: Bool = false
        var weakKnows: [String] = [] // ids in `knows` the user only mentioned (a partner named in a note), not someone they know
        var removedItemIds: [String] = [] // deleted moment / to-do / tag ids, so a backup merge never brings them back
        @Relationship(deleteRule: .cascade, inverse: \KeyDate.person) var keyDates: [KeyDate] = []
        @Relationship(deleteRule: .cascade, inverse: \Todo.person) var todos: [Todo] = []
        @Relationship(deleteRule: .cascade, inverse: \Moment.person) var moments: [Moment] = []

        init(id: String, name: String, context: String, alsoContext: String?, profession: String, story: String, tags: [String],
             from: Place, met: Place, livesNow: Place, lifeStage: String?, lastContacted: String, knows: [String],
             mutualNotes: [String: String], closeness: Int?) {
            self.id = id; self.name = name; self.context = context; self.alsoContext = alsoContext
            self.profession = profession; self.story = story; self.tags = tags
            self.from = from; self.met = met; self.livesNow = livesNow; self.lifeStage = lifeStage
            self.lastContacted = lastContacted; self.knows = knows; self.mutualNotes = mutualNotes; self.closeness = closeness
        }

        var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
        /// "job · city", without the parts a new person doesn't have yet.
        var subtitle: String {
            let known = { (s: String) in !s.isEmpty && s != "Unknown" && s != "Somewhere" } // "Somewhere" is the placeholder for no place
            let main = [profession, livesNow.city].filter(known).joined(separator: " · ")
            if !main.isEmpty { return main }
            // no job or city yet: say where they are from or where you met, so a row is never blank
            if known(from.city) { return "From \(from.city)" }
            let met = met.context ?? met.city
            return known(met) ? "Met at \(met)" : ""
        }
        var initials: String {
            let p = name.split(separator: " ")
            return ((p.first?.first.map(String.init) ?? "") + (p.count > 1 ? String(p.last!.first!) : "")).uppercased()
        }
    }

    @Model final class KeyDate {
        @Attribute(.unique) var id: String
        var label: String
        var month: Int
        var day: Int
        var year: Int?
        var person: Person?
        init(id: String, label: String, month: Int, day: Int, year: Int? = nil) { self.id = id; self.label = label; self.month = month; self.day = day; self.year = year }
    }
}

/// Current models (V3 plus Person.gender).
extension SchemaV4 {
    @Model final class Todo {
        @Attribute(.unique) var id: String
        var text: String
        var done: Bool
        var person: Person?
        var order: Int = 0 // relationships are unordered; display sorts by (order, id)
        init(id: String, text: String, done: Bool = false, order: Int = 0) { self.id = id; self.text = text; self.done = done; self.order = order }
    }

    @Model final class Moment {
        @Attribute(.unique) var id: String
        var date: String // ISO day
        var title: String
        var text: String?
        var transcript: String?
        var seconds: Int?
        var firstMeeting: Bool
        var person: Person?
        init(id: String, date: String, title: String, text: String? = nil, transcript: String? = nil, seconds: Int? = nil, firstMeeting: Bool = false) {
            self.id = id; self.date = date; self.title = title; self.text = text
            self.transcript = transcript; self.seconds = seconds; self.firstMeeting = firstMeeting
        }
    }

    @Model final class Person {
        @Attribute(.unique) var id: String
        var name: String
        var context: String // work | social | community | family | unsorted
        var alsoContext: String?
        var profession: String
        var story: String
        var tags: [String]
        var from: Place
        var met: Place
        var livesNow: Place
        var lifeStage: String?
        var lastContacted: String
        var knows: [String]
        var mutualNotes: [String: String]
        var closeness: Int?
        var updatedAt: Date?
        var remindEveryDays: Int? // nil = auto (30 / 60 / 120 days), 0 = never
        var metDateUnknown: Bool = false
        var weakKnows: [String] = [] // ids in `knows` the user only mentioned (a partner named in a note), not someone they know
        var removedItemIds: [String] = [] // deleted moment / to-do / tag ids, so a backup merge never brings them back
        var gender: String = "other" // "male" | "female" | "other": only chooses which blobs the avatar can be
        @Relationship(deleteRule: .cascade, inverse: \KeyDate.person) var keyDates: [KeyDate] = []
        @Relationship(deleteRule: .cascade, inverse: \Todo.person) var todos: [Todo] = []
        @Relationship(deleteRule: .cascade, inverse: \Moment.person) var moments: [Moment] = []

        init(id: String, name: String, context: String, alsoContext: String?, profession: String, story: String, tags: [String],
             from: Place, met: Place, livesNow: Place, lifeStage: String?, lastContacted: String, knows: [String],
             mutualNotes: [String: String], closeness: Int?) {
            self.id = id; self.name = name; self.context = context; self.alsoContext = alsoContext
            self.profession = profession; self.story = story; self.tags = tags
            self.from = from; self.met = met; self.livesNow = livesNow; self.lifeStage = lifeStage
            self.lastContacted = lastContacted; self.knows = knows; self.mutualNotes = mutualNotes; self.closeness = closeness
        }

        var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
        /// "job · city", without the parts a new person doesn't have yet.
        /// Someone only mentioned in another person's note (a partner), never met: every link is a weak one and the first note says so.
        var isMentionedOnly: Bool {
            !weakKnows.isEmpty && Set(knows).isSubset(of: Set(weakKnows)) && moments.count == 1 && (moments[0].transcript ?? "").contains(Capture.notMetYet)
        }
        var subtitle: String {
            let known = { (s: String) in !s.isEmpty && s != "Unknown" && s != "Somewhere" } // "Somewhere" is the placeholder for no place
            let main = [profession, livesNow.city].filter(known).joined(separator: " · ")
            if !main.isEmpty { return main }
            // no job or city yet: say where they are from or where you met, so a row is never blank
            if known(from.city) { return "From \(from.city)" }
            let met = met.context ?? met.city
            return known(met) ? "Met at \(met)" : ""
        }
        var initials: String {
            let p = name.split(separator: " ")
            return ((p.first?.first.map(String.init) ?? "") + (p.count > 1 ? String(p.last!.first!) : "")).uppercased()
        }
    }

    @Model final class KeyDate {
        @Attribute(.unique) var id: String
        var label: String
        var month: Int
        var day: Int
        var year: Int?
        var person: Person?
        init(id: String, label: String, month: Int, day: Int, year: Int? = nil) { self.id = id; self.label = label; self.month = month; self.day = day; self.year = year }
    }
}


extension Person {
    var orderedTodos: [Todo] { todos.sorted { ($0.order, $0.id) < ($1.order, $1.id) } }
    /// Appends a to-do after the existing ones.
    func addTodo(id: String, text: String) { todos.append(Todo(id: id, text: text, order: (todos.map(\.order).max() ?? -1) + 1)) }
}
