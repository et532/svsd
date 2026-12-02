import SwiftUI
import SwiftData

/// Long press on a person (a Connections row, a mindmap dot): open them, mark them talked to today, or delete them (confirmed, with Undo).
enum PersonActions {
    static func talked(_ p: Person, nav: Nav, context: ModelContext) {
        PeopleStore.talkedToday(p, in: context)
        nav.say("Marked as talked today")
    }

    /// Same as the profile's delete: a snapshot goes back with Undo, the mutual notes others had about them too.
    static func delete(_ p: Person, everyone: [Person], nav: Nav, context: ModelContext) {
        let id = p.id, name = p.firstName, ctx = context
        let snapshot = BackupFile(people: [p]), notes = PeopleStore.notesAbout(id, in: everyone)
        nav.forget(id)
        PeopleStore.delete([p], in: ctx)
        nav.say("\(name) deleted", undo: {
            PeopleStore.undoDelete(snapshot, notes: notes, in: ctx)
            nav.say("\(name) is back")
        })
    }
}

private struct DeleteDialog: ViewModifier {
    @Binding var person: Person?
    let everyone: [Person]
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    func body(content: Content) -> some View {
        content.confirmationDialog("Delete \(person?.name ?? "")?", isPresented: Binding(get: { person != nil }, set: { if !$0 { person = nil } }), titleVisibility: .visible) {
            Button("Delete person", role: .destructive) { if let p = person { PersonActions.delete(p, everyone: everyone, nav: nav, context: context) } }
        } message: {
            Text("Their moments and to-dos go too, and they leave other people's mutuals. You can undo it for a few seconds.")
        }
    }
}

/// "Add mutual" for whoever `person` holds: someone new (the Add flow, linked to them) or someone you already have.
private struct MutualFlow: ViewModifier {
    @Binding var person: Person?
    let everyone: [Person]
    @State private var picking: Person?
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    func body(content: Content) -> some View {
        content
            .confirmationDialog("Add a mutual", isPresented: Binding(get: { person != nil }, set: { if !$0 { person = nil } }), titleVisibility: .visible) {
                Button("Someone new") { if let p = person { nav.push(.add(mutualOf: p.id)) } }
                Button("Someone you know") { picking = person }
            }
            .sheet(item: $picking) { p in MutualPickerView(person: p, everyone: everyone) { PeopleStore.linkMutual(p, $0, in: context) } }
    }
}

extension View {
    func mutualDialog(_ person: Binding<Person?>, everyone: [Person]) -> some View { modifier(MutualFlow(person: person, everyone: everyone)) }
    /// The "Delete name?" confirmation for whoever `person` holds.
    func deleteDialog(_ person: Binding<Person?>, everyone: [Person]) -> some View { modifier(DeleteDialog(person: person, everyone: everyone)) }
}
