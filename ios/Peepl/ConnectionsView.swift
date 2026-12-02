import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ConnectionsView: View {
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @Query(sort: \Person.name) private var allPeople: [Person]
    @State private var sort = Sort.nameAZ
    @State private var snoozed = Nudges.load()
    @State private var deleting: Person?
    @State private var mutualFor: Person?
    @State private var intro: Bool   // the first-load stagger plays once, not on every scroll or filter change
    init(intro: Bool = true) { _intro = State(initialValue: intro) }
    @Environment(\.accessibilityReduceMotion) private var reduce
    private enum Sort: String, CaseIterable {
        case nameAZ = "Name A–Z", nameZA = "Name Z–A", location = "Location", job = "Job", recent = "Recently in touch"
    }
    private func visible(_ allPeople: [Person]) -> [Person] {
        var list = allPeople
        if let f = nav.showFilter { let ids = Set(f.ids); list = list.filter { ids.contains($0.id) } }
        func by(_ key: (Person) -> String) -> [Person] {
            list.sorted { (a, b) in
                let (x, y) = (key(a), key(b))
                if x.isEmpty != y.isEmpty { return !x.isEmpty } // blanks last
                return x == y ? a.name < b.name : x.localizedCaseInsensitiveCompare(y) == .orderedAscending
            }
        }
        switch sort {
        case .nameAZ: return list
        case .nameZA: return Array(list.reversed())
        case .location: return by { $0.livesNow.city == "Unknown" ? "" : $0.livesNow.city }
        case .job: return by { $0.profession }
        case .recent: return list.sorted { $0.lastContacted > $1.lastContacted }
        }
    }

    // Each of these walks every person (due: parses two dates each), so body computes them once and passes them down;
    // a computed property read per row made one Connections refresh cost seconds (PERF-AUDIT.md).
    private var dueAll: [Person] { Nudges.due(allPeople, today: Capture.today(), snoozed: snoozed) }
    private var coming: [KeyDates.Upcoming] {
        nav.showFilter == nil ? KeyDates.comingUp(allPeople.flatMap(\.keyDates), today: Date()).filter { $0.date.person != nil } : []
    }
    private func when(_ n: Int) -> String { n == 0 ? "Today" : n == 1 ? "Tomorrow" : "In \(n) days" }

    @ViewBuilder private func menu(_ p: Person) -> some View {
        Button { mutualFor = p } label: { Label("Add mutual", systemImage: "person.badge.plus") }
        Button(role: .destructive) { deleting = p } label: { Label("Delete", systemImage: "trash") }
    }

    var body: some View {
        let dueAll = self.dueAll, shown = visible(allPeople), coming = self.coming
        let people = shown.filter { !$0.isMentionedOnly }, throughOthers = shown.filter(\.isMentionedOnly)
        let dueIds = Set(dueAll.map(\.id))
        ZStack(alignment: .topLeading) {
        ScrollView {
                LazyVStack(spacing: 8) {
                    HStack {
                        Text("Connections")
                            .font(Theme.font(32, .regular))
                            .tracking(-1.28)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                    }
                    .padding(.bottom, 12)
                    if allPeople.isEmpty { EmptyPeople().padding(.top, 120).transition(.opacity.combined(with: .scale(scale: 0.96))) }
                    if !coming.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Coming up").font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted).padding(.leading, 4)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(coming, id: \.date.id) { u in
                                let p = u.date.person!
                                ProfileLink(id: p.id) { ComingRow(person: p, label: u.date.label, when: when(u.days)) }
                                    .contextMenu { menu(p) }
                                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                                    .accessibilityLabel("\(p.name), \(u.date.label), \(when(u.days).lowercased())")
                                    .accessibilityIdentifier("ComingUp-\(u.date.label)")
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    ForEach(Array(people.enumerated()), id: \.element.id) { i, p in
                        let row = ProfileLink(id: p.id) { Row(person: p, due: dueIds.contains(p.id)) }.contextMenu { menu(p) }
                        if intro && i < 10 { row.appear(i) } else { row }
                    }
                    if !throughOthers.isEmpty {
                        Text("Through other people").font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted).padding(.leading, 4).padding(.top, 16)
                            .frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader)
                        ForEach(throughOthers, id: \.id) { p in
                            ProfileLink(id: p.id) { Row(person: p, due: false) }.contextMenu { menu(p) }
                        }
                    }
                }
                .animation(Motion.animation(Motion.smooth, reduce: reduce), value: shown.map(\.id))
                .animation(Motion.animation(Motion.smooth, reduce: reduce), value: allPeople.isEmpty)
                .onAppear { snoozed = Nudges.load() }
                .task { try? await Task.sleep(for: .seconds(1)); intro = false }
                .padding(.horizontal, 16)
                .padding(.top, 51) // 78 from the safe area
                .padding(.bottom, 75) // 93 from the safe area
            }
            // As on the web: rows fade out by the middle of the top controls and of the ask bar. The scroll view itself stops where
            // nothing shows (27 / 18 in from the safe area), so hidden rows take no taps and receding under a profile (RootView)
            // has no row edge to show. Don't cover the ends with an overlay instead: Add person then opened the row beneath it.
            .mask {
                VStack(spacing: -1) { // overlapped, or the receded (scaled) mask shows a hairline where the pieces meet
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 50) // ends above the title (78)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 56) // ends under the last row (93)
                }
            }
            .padding(.top, 27).padding(.bottom, 18)
            .ignoresSafeArea(.keyboard)
            .deleteDialog($deleting, everyone: allPeople)
            .mutualDialog($mutualFor, everyone: allPeople)
            sortButton.padding(.leading, 16 + 100 + 8) // beside the view toggle, as Filters is on the mindmap
        }
    }

    private var sortButton: some View {
        Menu {
            Picker("Sort by", selection: $sort) {
                ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
        } label: {
            Image(systemName: "slider.horizontal.3").font(Theme.font(18)).foregroundStyle(Theme.ink)
                .frame(width: 54, height: 54)
                .overlay(alignment: .topTrailing) { if sort != .nameAZ { Circle().fill(Theme.accent).frame(width: 10, height: 10).padding(13) } }
                .pastel(in: Circle())
        }
        .buttonStyle(PressStyle(scale: 0.96))
        .accessibilityLabel("Sort").accessibilityValue(sort.rawValue)
    }
}

private struct ComingRow: View {
    let person: Person, label: String, when: String
    var body: some View {
        HStack(spacing: 12) {
            Avatar(id: person.id, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).font(Theme.font(16, .medium)).foregroundStyle(Theme.ink)
                Text("\(label) · \(when.lowercased())").font(Theme.font(13)).foregroundStyle(Theme.inkMuted).lineLimit(1)
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right").font(Theme.font(13, .semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .frame(height: 70)
        .glass(20)
    }
}

private struct Row: View {
    let person: Person
    var due = false

    var body: some View {
        HStack(spacing: 12) {
            Avatar(id: person.id, size: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(person.name).font(Theme.font(16, .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(person.subtitle)
                    .font(Theme.font(13)).foregroundStyle(Theme.inkMuted).lineLimit(1)
            }
            Spacer(minLength: 8)
            if due { Circle().fill(Theme.night).frame(width: 8, height: 8).accessibilityLabel("Reach out") }
            Image(systemName: "chevron.right").font(Theme.font(13, .semibold)).foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 70)
        .glass(20)
    }
}

/// Nobody yet (a new user, or everyone deleted): say so and offer the Add flow.
struct EmptyPeople: View {
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @State private var importing = false
    var body: some View {
        VStack(spacing: 10) {
            Text("No one here yet").font(Theme.font(20, .medium)).foregroundStyle(Theme.ink)
            Text("Add the first person you want to remember:\nwho they are, where you met, their story.")
                .font(Theme.font(14)).foregroundStyle(Theme.inkMuted).multilineTextAlignment(.center)
            Button { nav.push(.add(mutualOf: nil)) } label: {
                Text("Add someone").font(Theme.font(15, .medium)).foregroundStyle(.white)
                    .padding(.horizontal, 18).frame(height: 44).background(Theme.night, in: .capsule)
            }
            .buttonStyle(PressStyle(scale: 0.95)).padding(.top, 6)
            VStack(spacing: 0) { // 44 pt each, touching, so neither tap area overlaps the other
                Button { Seed.loadSamples(context) } label: {
                    Text("Try with sample people").font(Theme.font(14)).foregroundStyle(Theme.inkMuted).padding(.horizontal, 16).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.95))
                Button { importing = true } label: {
                    Text("Restore from a backup file").font(Theme.font(14)).foregroundStyle(Theme.inkMuted).padding(.horizontal, 16).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.95))
            }
        }
        .frame(maxWidth: .infinity)
        .backupImporter(isPresented: $importing)
    }
}
