import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct ConnectionsView: View {
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @Query(sort: \Person.name) private var allPeople: [Person]
    @State private var sort = Sort.nameAZ
    @State private var snoozed = Nudges.load()
    @State private var intro = true   // the first-load stagger plays once, not on every scroll or filter change
    @Environment(\.accessibilityReduceMotion) private var reduce
    private enum Sort: String, CaseIterable {
        case nameAZ = "Name A–Z", nameZA = "Name Z–A", location = "Location", job = "Job", recent = "Recently in touch"
    }
    private var people: [Person] {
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

    private var dueAll: [Person] { Nudges.due(allPeople, today: Capture.today(), snoozed: snoozed) }
    private var dueIds: Set<String> { Set(dueAll.map(\.id)) }

    private var coming: [KeyDates.Upcoming] {
        nav.showFilter == nil ? KeyDates.comingUp(allPeople.flatMap(\.keyDates), today: Date()).filter { $0.date.person != nil } : []
    }
    private func when(_ n: Int) -> String { n == 0 ? "Today" : n == 1 ? "Tomorrow" : "In \(n) days" }

    private var reachVisible: Bool { nav.showFilter == nil && !dueAll.isEmpty }

    var body: some View {
        ScrollView {
                LazyVStack(spacing: 8) {
                    HStack {
                        Text("Connections")
                            .font(Theme.font(32, .regular))
                            .tracking(-1.28)
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Menu {
                            Picker("Sort by", selection: $sort) {
                                ForEach(Sort.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                        } label: {
                            Image(systemName: "line.3.horizontal.decrease").font(Theme.font(18)).foregroundStyle(Theme.ink).frame(width: 44, height: 44).contentShape(.rect)
                        }
                        .buttonStyle(PressStyle(scale: 0.95))
                        .accessibilityLabel("Sort")
                    }
                    .padding(.bottom, 12)
                    if allPeople.isEmpty { EmptyPeople().padding(.top, 120).transition(.opacity.combined(with: .scale(scale: 0.96))) }
                    if !coming.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Coming up").font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted).padding(.leading, 4)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(coming, id: \.date.id) { u in
                                let p = u.date.person!
                                Button { nav.push(.profile(p.id)) } label: { ComingRow(person: p, label: u.date.label, when: when(u.days)) }
                                    .buttonStyle(PressStyle(scale: 0.98))
                                    .accessibilityElement(children: .ignore).accessibilityAddTraits(.isButton)
                                    .accessibilityLabel("\(p.name), \(u.date.label), \(when(u.days).lowercased())")
                                    .accessibilityIdentifier("ComingUp-\(u.date.label)")
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    if nav.showFilter == nil, !dueAll.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Reach out").font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted).padding(.leading, 4)
                            ForEach(dueAll.prefix(5), id: \.id) { p in
                                ProfileLink(id: p.id) { Row(person: p, due: true) }
                            }
                        }
                        .padding(.bottom, 8)
                    }
                    ForEach(Array(people.enumerated()), id: \.element.id) { i, p in
                        let row = ProfileLink(id: p.id) { Row(person: p, due: dueIds.contains(p.id)) }
                        if intro && i < 10 { row.appear(i) } else { row }
                    }
                }
                .animation(Motion.animation(Motion.smooth, reduce: reduce), value: people.map(\.id))
                .animation(Motion.animation(Motion.smooth, reduce: reduce), value: allPeople.isEmpty)
                .onAppear { snoozed = Nudges.load(); nav.reachOutVisible = reachVisible }
                .onDisappear { nav.reachOutVisible = false }
                .onChange(of: reachVisible) { nav.reachOutVisible = reachVisible }
                .task { try? await Task.sleep(for: .seconds(1)); intro = false }
                .padding(.horizontal, 16)
                .padding(.top, 78)
                .padding(.bottom, 100)
            }
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            // As on the web: rows fade out by the middle of the top controls and of the ask bar, and are gone beyond (the mask
            // is laid out in the safe area, so clear outside it). So receding under a profile (RootView) has no row edge to show.
            .mask {
                VStack(spacing: -1) { // overlapped, or the receded (scaled) mask shows a hairline where the pieces meet
                    LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 50).padding(.top, 27) // ends above the title (78)
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 56).padding(.bottom, 28) // ends under the last row (100)
                }
                .ignoresSafeArea(.keyboard)
            }
            // the mask hides rows but they would still take taps: swallow them where nothing shows (same 27 / 28 as above)
            .overlay(alignment: .top) { shield(27, .top) }
            .overlay(alignment: .bottom) { shield(28, .bottom).ignoresSafeArea(.keyboard) }
    }

    private func shield(_ height: CGFloat, _ edge: Edge.Set) -> some View {
        Color.clear.frame(height: height)
            .background { Color.clear.contentShape(.rect).onTapGesture {}.ignoresSafeArea(edges: edge) }
            .accessibilityHidden(true)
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
