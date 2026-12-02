import SwiftUI
import SwiftData
import PhotosUI

/// Edit a person's name, job, places, story and closeness. The id never changes, so the avatar stays.
struct EditPersonView: View {
    let person: Person
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var f: PeopleStore.Edits
    @State private var confirmDiscard = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var newPhoto: Data? // chosen here, stored on Save
    @State private var removePhoto = false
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
                    photoRow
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
                    Button("Cancel") { if f == original && newPhoto == nil && !removePhoto { dismiss() } else { confirmDiscard = true } }.accessibilityIdentifier("EditCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        PeopleStore.edit(person, f, in: context)
                        if let d = newPhoto { PhotoStore.save(d, id: person.id) } else if removePhoto { PhotoStore.remove(person.id) }
                        dismiss()
                    }
                        .disabled(!canSave).accessibilityIdentifier("EditSave")
                }
            }
            .confirmationDialog("Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard changes", role: .destructive) { dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
        }
        .interactiveDismissDisabled(f != original || newPhoto != nil || removePhoto)
    }

    private var hasPhoto: Bool { newPhoto != nil || (!removePhoto && Blobs.registry.photos[person.id] != nil) }

    private var photoRow: some View {
        HStack(spacing: 16) {
            Group {
                if let d = newPhoto, let img = UIImage(data: d) { Image(uiImage: img).resizable().scaledToFill().frame(width: 72, height: 72).clipShape(Circle()) }
                else if removePhoto { Avatar(id: person.id, size: 72, ignoringPhoto: true) }
                else { Avatar(id: person.id, size: 72) }
            }
            VStack(alignment: .leading, spacing: 4) {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Text(hasPhoto ? "Change photo" : "Add your own photo").font(Theme.font(15, .medium)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14).frame(minHeight: 44).pastel(in: Capsule())
                }
                .accessibilityIdentifier("EditPhoto")
                if hasPhoto {
                    Button("Use the blob again") { newPhoto = nil; pickerItem = nil; removePhoto = true }
                        .font(Theme.font(13)).foregroundStyle(Theme.inkMuted).frame(minHeight: 32).accessibilityIdentifier("EditPhotoRemove")
                }
            }
            Spacer(minLength: 0)
        }
        .onChange(of: pickerItem) {
            guard let item = pickerItem else { return }
            Task { if let d = try? await item.loadTransferable(type: Data.self) { newPhoto = d; removePhoto = false } }
        }
    }

    private func label(_ s: String) -> some View { Text(s).font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted) }

    private func field(_ title: String, _ text: Binding<String>, id: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            label(title)
            TextField(title, text: text).font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier(id)
        }
    }
}
