import SwiftUI
import SwiftData

/// Add or edit an important date (birthday, anniversary, anything). Month and day; the year is optional.
struct KeyDateEditView: View {
    let person: Person
    let existing: KeyDate?
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var month: Int
    @State private var day: Int
    @State private var withYear: Bool
    @State private var year: Int

    private static let months = Calendar.current.monthSymbols
    private static let thisYear = Calendar.current.component(.year, from: Date())

    init(person: Person, existing: KeyDate?) {
        self.person = person; self.existing = existing
        _label = State(initialValue: existing?.label ?? "Birthday")
        _month = State(initialValue: existing?.month ?? 1)
        _day = State(initialValue: existing?.day ?? 1)
        _withYear = State(initialValue: existing?.year != nil)
        _year = State(initialValue: existing?.year ?? Self.thisYear - 30)
    }

    private var maxDay: Int {
        if month == 2, withYear { return Calendar.current.range(of: .day, in: .month, for: Calendar.current.date(from: DateComponents(year: year, month: 2))!)?.count ?? 29 }
        return [2: 29, 4: 30, 6: 30, 9: 30, 11: 30][month] ?? 31
    }
    private var canSave: Bool { !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        ForEach(["Birthday", "Anniversary"], id: \.self) { t in
                            Button { label = t } label: { ProfileChip(text: t, ghost: label != t) }
                                .buttonStyle(PressStyle(scale: 0.95)).accessibilityIdentifier("KeyDateKind-\(t)")
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        caption("Label")
                        TextField("Birthday, anniversary, …", text: $label).font(Theme.font(16)).padding(14).pastel(in: RoundedRectangle(cornerRadius: 16)).accessibilityIdentifier("KeyDateLabel")
                    }
                    HStack {
                        caption("Date")
                        Spacer()
                        Picker("Month", selection: $month) { ForEach(1...12, id: \.self) { Text(Self.months[$0 - 1]).tag($0) } }
                            .accessibilityIdentifier("KeyDateMonth")
                        Picker("Day", selection: $day) { ForEach(1...maxDay, id: \.self) { Text("\($0)").tag($0) } }
                            .accessibilityIdentifier("KeyDateDay")
                    }
                    .padding(.horizontal, 14).padding(.vertical, 6).glass(16)
                    .onChange(of: month) { _, _ in day = min(day, maxDay) }
                    .onChange(of: year) { _, _ in day = min(day, maxDay) }
                    .onChange(of: withYear) { _, _ in day = min(day, maxDay) }
                    HStack {
                        Toggle("Include the year", isOn: $withYear).font(Theme.font(15)).accessibilityIdentifier("KeyDateYearToggle")
                        if withYear {
                            Picker("Year", selection: $year) { ForEach((1900...Self.thisYear).reversed(), id: \.self) { Text(String($0)).tag($0) } }
                                .accessibilityIdentifier("KeyDateYear")
                        }
                    }
                    .padding(.horizontal, 14).padding(.vertical, 8).glass(16)
                }
                .padding(20)
                .tint(Theme.ink) // pickers and the toggle use the app's ink, not system blue
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(existing == nil ? "Add a date" : "Edit date").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("KeyDateCancel") }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if PeopleStore.saveKeyDate(existing, of: person, label: label, month: month, day: day, year: withYear ? year : nil, in: context) { dismiss() }
                    }.disabled(!canSave).accessibilityIdentifier("KeyDateSave")
                }
            }
        }
        .presentationDetents([.large])
    }

    private func caption(_ s: String) -> some View { Text(s).font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted) }
}
