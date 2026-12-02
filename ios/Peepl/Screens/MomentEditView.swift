import SwiftUI
import SwiftData

/// Edit a moment's title, note and date. Saves through `PeopleStore.editMoment`.
struct MomentEditView: View {
    let moment: Moment
    let person: Person
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var note: String
    @State private var day: Date
    private let originalDate: String

    private static let iso: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f }()

    init(moment: Moment, person: Person) {
        self.moment = moment; self.person = person
        originalDate = moment.date
        _title = State(initialValue: moment.title)
        _note = State(initialValue: moment.transcript ?? moment.text ?? "")
        _day = State(initialValue: Self.pickerDay(moment.date))
    }

    /// Where the picker starts; a partial date ("2023", "2023-05") shows the day it counts as contact.
    static func pickerDay(_ stored: String) -> Date { iso.date(from: PeopleStore.contactDay(stored)) ?? Date() }

    /// The date to save: an untouched picker keeps the stored string, partial or not.
    static func savedDate(_ picked: Date, stored: String) -> String {
        let day = iso.string(from: picked)
        return day == iso.string(from: pickerDay(stored)) ? stored : day
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        label("Title")
                        TextField("Title", text: $title).font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier("MomentTitleField")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        label("Note")
                        TextField("Note", text: $note, axis: .vertical).lineLimit(3...8)
                            .font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier("MomentNoteField")
                    }
                    HStack {
                        label("Date")
                        Spacer()
                        DatePicker("Date", selection: $day, in: ...Date(), displayedComponents: .date).labelsHidden().accessibilityIdentifier("MomentDate")
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Edit moment").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("MomentEditCancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        PeopleStore.editMoment(moment, of: person, title: title, note: note, date: Self.savedDate(day, stored: originalDate), in: context)
                        dismiss()
                    }.accessibilityIdentifier("MomentEditSave")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func label(_ s: String) -> some View { Text(s).font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted) }
}
