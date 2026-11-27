import SwiftUI

/// Pick someone already in your list to link as a mutual (not yourself, not anyone already linked).
struct MutualPickerView: View {
    let person: Person
    let everyone: [Person]
    let onPick: (Person) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var matches: [Person] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        return everyone.filter { $0.id != person.id && !person.knows.contains($0.id) && (q.isEmpty || $0.name.lowercased().contains(q)) }
            .sorted { $0.name < $1.name }.prefix(60).map { $0 }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(matches) { p in
                        Button { onPick(p); dismiss() } label: {
                            HStack(spacing: 12) {
                                Avatar(id: p.id, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(p.name).font(Theme.font(16, .medium)).foregroundStyle(Theme.ink)
                                    if !p.subtitle.isEmpty { Text(p.subtitle).font(Theme.font(13)).foregroundStyle(Theme.inkMuted) }
                                }
                                Spacer()
                            }
                            .padding(12).glass(16).contentShape(.rect)
                        }
                        .buttonStyle(PressStyle(scale: 0.98)).accessibilityLabel(p.name).accessibilityIdentifier("MutualPick")
                    }
                    if matches.isEmpty { Text("No one else to link.").font(Theme.font(14)).foregroundStyle(Theme.inkMuted).padding(.top, 24) }
                }
                .padding(16)
            }
            .background(Theme.bg.ignoresSafeArea())
            .scrollDismissesKeyboard(.interactively)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search your people")
            .navigationTitle("Who does \(person.firstName) know?").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.accessibilityIdentifier("MutualPickCancel") } }
        }
    }
}
