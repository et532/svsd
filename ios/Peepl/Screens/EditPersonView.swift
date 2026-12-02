import SwiftUI
import SwiftData

/// Edit a person's name, job, places, story and closeness. The id never changes, so the avatar stays.
struct EditPersonView: View {
    let person: Person
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var f: PeopleStore.Edits
    @State private var confirmDiscard = false
    private let original: PeopleStore.Edits

    init(person: Person) {
        self.person = person
        let e = PeopleStore.Edits(person)
        original = e; _f = State(initialValue: e)
    }

    private var canSave: Bool { !f.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    field("Name", $f.name, id: "EditName")
                    field("Job", $f.job, id: "EditJob")
                    field("From", $f.from, id: "EditFrom")
                    field("Met at", $f.met, id: "EditMet")
                    field("Lives now", $f.lives, id: "EditLives")
                    VStack(alignment: .leading, spacing: 6) {
                        label("Story")
                        TextField("Story", text: $f.story, axis: .vertical).lineLimit(3...8)
                            .font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier("EditStory")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        label("Avatar style")
                        Picker("Avatar style", selection: $f.gender) {
                            Text("Male").tag(Gender.male); Text("Female").tag(Gender.female); Text("Other").tag(Gender.other)
                        }.pickerStyle(.segmented).accessibilityIdentifier("EditGender")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        label("Closeness")
                        Picker("Closeness", selection: $f.closeness) {
                            Text("Not set").tag(Int?.none)
                            Text("Acquaintance").tag(Int?.some(1)); Text("Friend").tag(Int?.some(2)); Text("Close").tag(Int?.some(3))
                        }.pickerStyle(.segmented).accessibilityIdentifier("EditCloseness")
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Edit person").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if f == original { dismiss() } else { confirmDiscard = true } }.accessibilityIdentifier("EditCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { PeopleStore.edit(person, f, in: context); dismiss() }
                        .disabled(!canSave).accessibilityIdentifier("EditSave")
                }
            }
            .confirmationDialog("Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(f != original)
    }

    private func label(_ s: String) -> some View { Text(s).font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted) }

    private func field(_ title: String, _ text: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            label(title)
            TextField(title, text: text).font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier(id)
        }
    }
}
