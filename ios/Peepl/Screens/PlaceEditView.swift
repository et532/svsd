import SwiftUI
import SwiftData

/// Edit one "Where" tile. Saves through `PeopleStore.edit` with only that field changed.
struct PlaceEditView: View {
    enum Field: String, Identifiable {
        case from = "From", met = "Met", lives = "Lives"
        var id: Self { self }
        var title: String { self == .lives ? "Lives now" : rawValue }
        var key: WritableKeyPath<PeopleStore.Edits, String> {
            switch self {
            case .from: \.from
            case .met: \.met
            case .lives: \.lives
            }
        }
    }

    /// What `PeopleStore.createPerson` stores when the meeting place isn't known.
    private static let somewhere = "Somewhere"

    let person: Person
    let field: Field
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(person: Person, field: Field) {
        self.person = person; self.field = field
        let now = PeopleStore.Edits(person)[keyPath: field.key]
        let placeholder = now == "Unknown" || (field == .met && now == Self.somewhere)
        _text = State(initialValue: placeholder ? "" : now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(field.title).font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted)
                    TextField(field.title, text: $text).font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier("PlaceField")
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Edit place").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("PlaceEditCancel") }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(); dismiss() }.accessibilityIdentifier("PlaceEditSave") }
            }
        }
        .presentationDetents([.medium])
    }

    private func save() {
        var edits = PeopleStore.Edits(person)
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        edits[keyPath: field.key] = field == .met && t.isEmpty ? Self.somewhere : t
        PeopleStore.edit(person, edits, in: context)
    }
}
