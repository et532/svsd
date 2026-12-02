import SwiftUI
import SwiftData

struct ProfileView: View {
    let person: Person
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @Query private var everyone: [Person]
    @State private var scrolled: CGFloat = 0
    @State private var heroHeight: CGFloat = 0
    @State private var safeTop: CGFloat = 0
    @State private var openMoment: String?
    @State private var addingTag = false
    @State private var addingTodo = false
    @State private var confirmDelete = false
    @State private var editing = false
    @State private var deleted = false
    @State private var newMoment: String?
    @State private var hidden: Set<String> = [] // view state only: deleted items wait here for their Undo toast; the model is untouched until commit
    @State private var editingMoment: Moment?
    @State private var editingTodo: Todo?
    @State private var placeField: PlaceEditView.Field?
    @State private var dateSheet: KeyDateSheet?
    @State private var todoText = ""
    @State private var addBounce = 0
    @State private var addMutualChoice = false
    @State private var pickingMutual = false
    @State private var snoozed = Nudges.load()
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var position = ScrollPosition()

    /// Runs `body` with a Motion animation (a short fade under Reduce Motion).
    private func go(_ a: Animation, _ body: () -> Void) { withAnimation(Motion.animation(a, reduce: reduce), body) }
    /// Slides / scales are plain fades under Reduce Motion.
    private func tr(_ t: AnyTransition) -> AnyTransition { reduce ? .opacity : t }

    private var blob: Blob { Blobs.blob(for: person.id) }
    private var moments: [Moment] { person.moments.filter { !hidden.contains($0.id) }.sorted { $0.date > $1.date } }
    private var mutuals: [Person] { person.knows.filter { !hidden.contains("mutual:" + $0) }.compactMap { id in everyone.first { $0.id == id } } }
    private var metDate: String {
        MetDate.label(for: person)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()
            aura
            ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    // only holds the banner's room: the one you see is pinned above the scroll and shrinks
                    hero().hidden().onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heroHeight = $0 }
                    VStack(alignment: .leading, spacing: 24) {
                        touch
                        summary.appear(0)
                        todos.appear(1)
                        remindRow
                        where_.appear(2)
                        datesSection
                        mutualsRow.appear(3)
                        momentsList.appear(4)
                    }
                    .padding(.horizontal, 16).padding(.top, 20).padding(.bottom, 100)
                }
                .offset(y: min(scrolled, 0)) // the page stays put: pulling down at the top can't open a gap under the banner
            }
            .scrollPosition($position)
            .scrollTargetBehavior(SnapBanner(travel: pin.travel))
            .scrollDismissesKeyboard(.immediately) // leaving an inline field saves it
            .ignoresSafeArea(edges: .top) // hero runs under the status bar
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in scrolled = y }
            .onChange(of: newMoment) { _, id in
                guard let id else { return }
                go(Motion.smooth) { proxy.scrollTo(id, anchor: .center) }
                newMoment = nil
            }
            }
            hero(pin).ignoresSafeArea(edges: .top).allowsHitTesting(false) // scrolls start on it too
            topBar
        }
        .safeAreaInset(edge: .bottom) {
            if !addingTag && !addingTodo { // the inline field has the keyboard
                Composer(placeholder: "Add a moment", onSend: { text in
                    go(Motion.smooth) {
                        let m = PeopleStore.addMoment(to: person, note: text, in: context)
                        openMoment = m.id
                        newMoment = m.id
                        nav.say(PeopleStore.savedToast(m))
                    }
                }, people: everyone, docked: true)
                .padding([.horizontal, .bottom], AskBar.inset)
                .background(alignment: .bottom) {
                    // a soft darkening behind the input, so it reads as something to tap
                    LinearGradient(colors: [Theme.shade.opacity(0), Theme.shade.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 190).ignoresSafeArea(edges: .bottom).allowsHitTesting(false)
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom) // the composer's gap is measured from the screen edge; the keyboard still lifts it
        .onAppear {
            if let y = nav.takeScroll(person.id) { position.scrollTo(y: y) } // back from "View connections"
            if let f = nav.fresh, person.moments.contains(where: { $0.id == f }) { openMoment = f; nav.fresh = nil }
        }
        .sheet(isPresented: $editing) { EditPersonView(person: person) }
        .sheet(isPresented: $pickingMutual) {
            MutualPickerView(person: person, everyone: everyone) { PeopleStore.linkMutual(person, $0, in: context) }
        }
        .confirmationDialog("Add a mutual", isPresented: $addMutualChoice, titleVisibility: .visible) {
            Button("Someone new") { nav.push(.add(mutualOf: person.id)) }.accessibilityIdentifier("MutualNew")
            Button("Someone you know") { pickingMutual = true }.accessibilityIdentifier("MutualKnown")
        }
        .sheet(item: $editingMoment) { MomentEditView(moment: $0, person: person) }
        .sheet(item: $dateSheet) { KeyDateEditView(person: person, existing: $0.date) }
        .sheet(item: $placeField) { PlaceEditView(person: person, field: $0) }
        .alert("Edit to-do", isPresented: Binding(get: { editingTodo != nil }, set: { if !$0 { editingTodo = nil } })) {
            TextField("To-do", text: $todoText).accessibilityIdentifier("TodoEditField")
            Button("Cancel", role: .cancel) {}
            Button("Save") { if let t = editingTodo { PeopleStore.editTodo(t, of: person, text: todoText, in: context) } }
        }
        .sensoryFeedback(.warning, trigger: deleted)
        // Delete only once the profile is off screen: it is still drawn while it slides away, and reading a deleted person traps.
        // Undo tapped before it got here (`undoneDeletes`): the person is still stored, so nothing is deleted.
        .onDisappear { if deleted, nav.undoneDeletes.remove(person.id) == nil { PeopleStore.delete([person], in: context) } }
        .confirmationDialog("Delete \(person.name)?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete person", role: .destructive) { deletePerson() }
        } message: {
            Text("Their moments and to-dos go too, and they leave other people's mutuals. You can undo it for a few seconds.")
        }
    }

    /// Web dateLabel: "Today" or "Oct 22".
    private func dayLabel(_ iso: String) -> String {
        if String(iso.prefix(10)) == Capture.today() { return "Today" }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX")
        guard let d = f.date(from: String(iso.prefix(10))) else { return iso }
        f.dateFormat = "MMM d"
        return f.string(from: d)
    }

    /// Tags other people have that this person doesn't, most common first.
    private var tagIdeas: [String] {
        var count: [String: Int] = [:]
        for x in everyone { for t in x.tags where !person.tags.contains(t) { count[t, default: 0] += 1 } }
        return count.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(4).map(\.key)
    }

    /// Hides `key` now; the model changes only in `commit` when the Undo toast ends.
    private func removeWithUndo(_ key: String, label: String, commit: @escaping () -> Void) {
        nav.deleteWithUndo(label: label, hide: { go(Motion.snap) { _ = hidden.insert(key) } }, commit: commit,
                           restore: { go(Motion.snap) { _ = hidden.remove(key) } })
    }

    private func addTag(_ text: String?) {
        guard let tag = text?.lowercased(), !person.tags.contains(tag) else { go(Motion.snap) { addingTag = false }; return }
        go(Motion.snap) { addingTag = false; PeopleStore.addTag(tag, to: person, in: context) }
    }

    private func addTodo(_ text: String?) {
        guard let text else { go(Motion.snap) { addingTodo = false }; return }
        go(Motion.smooth) { addingTodo = false; PeopleStore.addTodo(text, to: person, in: context) }
    }

    /// Confirmed delete with an Undo toast. Undo puts back a snapshot (the backup format) and the mutual notes others had about them.
    private func deletePerson() {
        let id = person.id, name = person.firstName, ctx = context, nav = nav
        let snapshot = BackupFile(people: [person])
        let notes = PeopleStore.notesAbout(id, in: everyone)
        deleted.toggle()
        nav.forget(id)
        nav.say("\(name) deleted", undo: {
            let stored = (try? ctx.fetchCount(FetchDescriptor<Person>(predicate: #Predicate { $0.id == id }))) ?? 0
            if stored == 0 { // already deleted: put them back
                PeopleStore.undoDelete(snapshot, notes: notes, in: ctx)
            } else {
                nav.undoneDeletes.insert(id) // the profile is still sliding away; its onDisappear skips the delete
            }
            nav.say("\(name) is back")
        })
    }

    private var isDue: Bool { !Nudges.due([person], today: Capture.today(), snoozed: snoozed).isEmpty }

    private func talked() {
        go(Motion.smooth) { PeopleStore.talkedToday(person, in: context); snoozed = Nudges.load() }
        nav.say("Marked as talked today")
    }

    private func pill(_ t: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { ProfileChip(text: t, button: true).hitArea(0, 6) }.buttonStyle(PressStyle(scale: 0.95))
    }

    /// Losing-touch card when due; otherwise when you last talked, with the button (hidden only when the line reads "Today":
    /// `lastContacted` can be today underneath a year or month meeting, and that can still be marked).
    @ViewBuilder private var touch: some View {
        if isDue, let d = Nudges.daysSince(person.lastContacted, today: Capture.today()) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Haven't talked in \(d) days").font(Theme.font(15, .medium)).foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    pill("Mark talked today", talked)
                    pill("Snooze 30 days") {
                        go(Motion.smooth) { Nudges.snooze(person.id); snoozed = Nudges.load() }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16).glass(20)
            .transition(tr(.opacity))
        } else {
            let line = LastTalked.line(person.lastContacted, moments: person.moments.map(\.date), mark: PeopleStore.talkedMarks()[person.id])
            HStack(spacing: 8) {
                Text("Last talked: \(line)").font(Theme.font(13)).foregroundStyle(Theme.inkMuted).frame(maxWidth: .infinity, alignment: .leading)
                if line != "Today" { pill("Mark talked today", talked) }
            }
        }
    }

    private var aura: some View {
        let c = blob.soft
        return PastelAura(orbs: [.init(color: c[0], size: 360, x: -140, y: 360), .init(color: c[1], size: 320, x: 160, y: 620)])
            .equatable()
    }

    private var pin: HeroPin { HeroPin(height: heroHeight, top: safeTop, scrolled: scrolled) }

    private func hero(_ pin: HeroPin? = nil) -> ProfileHero {
        ProfileHero(id: person.id, name: person.name, subtitle: person.subtitle, met: metDate, pin: pin)
    }

    private var topBar: some View {
        let p = pin.progress
        return HStack {
            iconButton("chevron.left", label: "Back", id: nil, glass: 1 - p) { nav.pop() }
            Spacer()
            Menu {
                Button { editing = true } label: { Label("Edit", systemImage: "pencil") }.accessibilityIdentifier("EditPerson")
                // Merge arrives with M5
                Button(role: .destructive) { confirmDelete = true } label: { Label("Delete", systemImage: "trash") }.accessibilityIdentifier("DeletePerson")
            } label: { iconLabel("ellipsis", glass: 1 - p) }
            .accessibilityLabel("More").accessibilityIdentifier("More")
        }
        .padding(.horizontal, 12)
        .frame(height: HeroPin.bar)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { safeTop = $0 }
    }

    /// Pastel circle behind the icon on the expanded banner (`glass` 1), plain icon once the bar has collapsed (0).
    private func iconButton(_ icon: String, label: String, id: String?, glass: CGFloat, tint: Color = Theme.ink, action: @escaping () -> Void) -> some View {
        Button(action: action) { iconLabel(icon, glass: glass, tint: tint) }
        .buttonStyle(PressStyle(scale: 0.92)).accessibilityLabel(label).accessibilityIdentifier(id ?? label)
    }

    private func iconLabel(_ icon: String, glass: CGFloat, tint: Color = Theme.ink) -> some View {
        Image(systemName: icon).font(Theme.font(18, .semibold))
            .foregroundStyle(tint.mix(with: .white, by: 1 - glass)) // dark on the pastel circle, white once it is gone
            .frame(width: 44, height: 44).contentShape(.rect)
            .background { Circle().fill(Theme.surface.opacity(0.94)).opacity(glass) }
    }

    private func chip(_ t: String, ghost: Bool = false) -> some View { ProfileChip(text: t, ghost: ghost) }
    /// A tappable tag: drawn like the tags beside it, with a 44 pt tap area.
    private func tagButton(_ t: String) -> some View { chip(t, ghost: true).hitArea(3, 10) }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(person.story).font(Theme.font(15)).foregroundStyle(Theme.ink)
            FlowLayout(spacing: 6) {
                ForEach(person.tags.filter { !hidden.contains("tag:" + $0) }, id: \.self) { tag in
                    chip(tag).transition(tr(.scale.combined(with: .opacity)))
                        .contextMenu {
                            Button(role: .destructive) {
                                removeWithUndo("tag:" + tag, label: "Tag removed") { PeopleStore.removeTag(tag, from: person, in: context) }
                            } label: { Label("Remove", systemImage: "trash") }.accessibilityIdentifier("TagRemove")
                        }
                }
                if addingTag {
                    InlineField(placeholder: "New tag", size: 12, onDone: addTag).frame(width: 110)
                        .padding(.horizontal, 10).padding(.vertical, 4).overlay(Capsule().stroke(Theme.ink, lineWidth: 1)) // 4, not a tag's 5: a text field's line is taller
                        .transition(tr(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity)))
                } else {
                    Button { go(Motion.snap) { addingTag = true } } label: { tagButton("+ tag") }.buttonStyle(PressStyle(scale: 0.94)).accessibilityLabel("Add tag")
                        .transition(tr(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity)))
                }
            }
            .animation(Motion.animation(Motion.snap, reduce: reduce), value: person.tags)
            if addingTag, !tagIdeas.isEmpty {
                FlowLayout(spacing: 6) {
                    ForEach(tagIdeas, id: \.self) { t in
                        Button { addTag(t) } label: { tagButton(t) }.buttonStyle(PressStyle(scale: 0.94))
                    }
                }
                .transition(tr(.opacity.combined(with: .offset(y: 6))))
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glass(20)
    }

    private var todos: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Things to do with \(person.firstName)")
            // Figma: one card, rows split by hairlines
            VStack(spacing: 0) {
                ForEach(person.orderedTodos.filter { !hidden.contains($0.id) }) { t in
                    VStack(spacing: 0) {
                        Button { go(Motion.snap) { PeopleStore.setTodo(t, of: person, done: !t.done, in: context) } } label: {
                            TodoRowLabel(text: t.text, done: t.done, bounce: !reduce)
                        }
                        .buttonStyle(PressStyle(scale: 0.99))
                        .accessibilityLabel(t.text).accessibilityValue(t.done ? "Done" : "To do")
                        .sensoryFeedback(.selection, trigger: t.done)
                        .contextMenu {
                            Button { todoText = t.text; editingTodo = t } label: { Label("Edit", systemImage: "pencil") }.accessibilityIdentifier("TodoEdit")
                            Button(role: .destructive) {
                                removeWithUndo(t.id, label: "To-do deleted") { PeopleStore.deleteTodo(t, of: person, in: context) }
                            } label: { Label("Delete", systemImage: "trash") }.accessibilityIdentifier("TodoDelete")
                        }
                        Divider().padding(.leading, 16)
                    }
                    .transition(tr(.move(edge: .top).combined(with: .opacity)))
                }
                if addingTodo {
                    InlineField(placeholder: "Something to do with \(person.firstName)", size: 15, onDone: addTodo).padding(16)
                        .transition(tr(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity)))
                } else {
                    Button { go(Motion.snap) { addingTodo = true } } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "plus").font(Theme.font(12, .semibold))
                            Text("Add something to do").font(Theme.font(14))
                            Spacer()
                        }
                        .foregroundStyle(Theme.inkMuted).padding(16).contentShape(.rect)
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                    .transition(tr(.scale(scale: 0.9, anchor: .leading).combined(with: .opacity)))
                }
            }
            .glass(16)
        }
    }

    private static let remindChoices: [(String, Int?)] = [("Auto", nil), ("Every 2 weeks", 14), ("Every month", 30), ("Every 3 months", 90), ("Every 6 months", 180), ("Never", 0)]
    private var remindLabel: String {
        Self.remindChoices.first { $0.1 == person.remindEveryDays }?.0 ?? "Every \(person.remindEveryDays ?? 0) days"
    }

    private var remindRow: some View {
        Menu {
            ForEach(Self.remindChoices, id: \.0) { c in
                Button { go(Motion.snap) { PeopleStore.setRemind(c.1, of: person, in: context) } } label: {
                    if c.1 == person.remindEveryDays { Label(c.0, systemImage: "checkmark") } else { Text(c.0) }
                }.accessibilityIdentifier("Remind-\(c.0)")
            }
        } label: {
            HStack {
                Text("Remind me").font(Theme.font(15, .medium)).foregroundStyle(Theme.ink)
                Spacer()
                Text(remindLabel).font(Theme.font(14)).foregroundStyle(Theme.inkMuted)
                Image(systemName: "chevron.up.chevron.down").font(Theme.font(11, .semibold)).foregroundStyle(Theme.inkMuted)
            }
            .padding(16).contentShape(.rect)
        }
        .buttonStyle(PressStyle(scale: 0.99))
        .accessibilityIdentifier("RemindMe").accessibilityLabel("Remind me").accessibilityValue(remindLabel)
        // the card sits behind the Menu: its shadow on the label or the Menu itself shows as a box while the menu closes
        .background { Color.clear.glass(16) }
    }

    /// "today", "tomorrow", "in 12 days" for the next time this month / day comes round.
    private func when(_ k: KeyDate) -> String {
        let today = Date()
        guard let on = KeyDates.nextOccurrence(month: k.month, day: k.day, from: today),
              let n = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: today), to: on).day else { return "" }
        return n == 0 ? "today" : n == 1 ? "tomorrow" : "in \(n) days"
    }

    private func dateText(_ k: KeyDate) -> String {
        let m = Calendar.current.shortMonthSymbols[max(0, min(11, k.month - 1))]
        return k.year.map { "\(m) \(k.day), \($0)" } ?? "\(m) \(k.day)"
    }

    private var datesSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Dates")
            VStack(spacing: 0) {
                ForEach(person.keyDates.filter { !hidden.contains($0.id) }.sorted { ($0.month, $0.day, $0.id) < ($1.month, $1.day, $1.id) }) { k in
                    VStack(spacing: 0) {
                        Button { dateSheet = KeyDateSheet(date: k) } label: {
                            HStack {
                                Text(k.label).font(Theme.font(15, .medium)).foregroundStyle(Theme.ink)
                                Spacer()
                                Text("\(dateText(k)) · \(when(k))").font(Theme.font(13)).foregroundStyle(Theme.inkMuted)
                            }
                            .padding(16).contentShape(.rect)
                        }
                        .buttonStyle(PressStyle(scale: 0.99))
                        .accessibilityLabel("\(k.label), \(dateText(k)), \(when(k))")
                        .accessibilityIdentifier("KeyDateRow-\(k.label)")
                        .contextMenu {
                            Button { dateSheet = KeyDateSheet(date: k) } label: { Label("Edit", systemImage: "pencil") }.accessibilityIdentifier("KeyDateEdit")
                            Button(role: .destructive) {
                                removeWithUndo(k.id, label: "Date deleted") { PeopleStore.deleteKeyDate(k, of: person, in: context) }
                            } label: { Label("Delete", systemImage: "trash") }.accessibilityIdentifier("KeyDateDelete")
                        }
                        Divider().padding(.leading, 16)
                    }
                    .transition(tr(.move(edge: .top).combined(with: .opacity)))
                }
                Button { dateSheet = KeyDateSheet(date: nil) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "plus").font(Theme.font(12, .semibold))
                        Text("Add a date").font(Theme.font(14))
                        Spacer()
                    }
                    .foregroundStyle(Theme.inkMuted).padding(16).contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.95)).accessibilityIdentifier("AddDate")
            }
            .glass(16)
        }
    }

    private var where_: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Where")
            HStack(spacing: 8) {
                tile(.from, person.from.city)
                tile(.met, person.met.context == "Somewhere" ? "Unknown" : person.met.context ?? person.met.city)
                tile(.lives, person.livesNow.city)
            }
        }
    }

    private func tile(_ field: PlaceEditView.Field, _ value: String) -> some View {
        Button { placeField = field } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(field.title).font(Theme.font(12)).foregroundStyle(Theme.inkMuted)
                Text(value).font(Theme.font(14, .medium)).foregroundStyle(Theme.ink).lineLimit(2).multilineTextAlignment(.leading)
            }
            // maxHeight: the HStack gives every tile the tallest one's height
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).contentShape(.rect).glass(16)
        }
        .buttonStyle(PressStyle(scale: 0.97))
        .accessibilityIdentifier("Where-\(field.rawValue)")
    }

    private var mutualsRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                header("Mutuals")
                Spacer()
                Button { nav.viewConnections(person, scroll: scrolled) } label: { Text("View connections").hitArea(0, 14) }
                    .font(Theme.font(13, .medium)).foregroundStyle(Theme.inkMuted).buttonStyle(PressStyle(scale: 0.95))
            }
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    Button { addBounce += 1; addMutualChoice = true } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "plus").font(Theme.font(18)).foregroundStyle(Theme.inkMuted).symbolEffect(.bounce, value: reduce ? 0 : addBounce).frame(width: 48, height: 48)
                                .overlay(Circle().stroke(Theme.inkMuted.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                            Text("Add").font(Theme.font(12)).foregroundStyle(Theme.ink)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(PressStyle(scale: 0.92)).accessibilityLabel("Add mutual")
                    ForEach(mutuals) { m in
                        ProfileLink(id: m.id, scale: 0.92) {
                            VStack(spacing: 4) {
                                Avatar(id: m.id, size: 48)
                                Text(m.firstName).font(Theme.font(12)).foregroundStyle(Theme.ink)
                                if let note = person.mutualNotes[m.id] {
                                    Text(note).font(Theme.font(11)).foregroundStyle(Theme.inkMuted).lineLimit(2).frame(maxWidth: 72)
                                }
                            }
                        }
                        .accessibilityLabel(m.name)
                        .contextMenu {
                            Button(role: .destructive) {
                                removeWithUndo("mutual:" + m.id, label: "Mutual removed") { PeopleStore.unlinkMutual(person, m, in: context) }
                            } label: { Label("Remove", systemImage: "trash") }.accessibilityIdentifier("MutualRemove")
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            // fades out at the trailing edge, so a row that runs on reads as scrollable
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.88), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
        }
    }

    private var momentsList: some View {
        VStack(alignment: .leading, spacing: 8) {
            header("Moments")
            ForEach(moments) { m in
                let open = openMoment == m.id
                VStack(alignment: .leading, spacing: 10) {
                    Button { go(Motion.smooth) { openMoment = open ? nil : m.id } } label: {
                        MomentRowLabel(date: dayLabel(m.date), title: m.title, open: open)
                    }
                    .buttonStyle(PressStyle(scale: 0.98)).accessibilityValue(open ? "Open" : "Closed")
                    if open {
                        VStack(alignment: .leading, spacing: 10) {
                            if let text = m.text, text != m.title {
                                Text(text).font(Theme.font(14)).foregroundStyle(Theme.inkMuted).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if let t = m.transcript { VoiceNote(transcript: t, seconds: m.seconds) }
                        }
                        .transition(tr(.opacity.combined(with: .move(edge: .top))))
                    }
                }
                .padding(14).glass(16)
                .contextMenu {
                    Button { editingMoment = m } label: { Label("Edit", systemImage: "pencil") }.accessibilityIdentifier("MomentEdit")
                    if PeopleStore.canDelete(m) { // the first meeting can be edited, not deleted
                        Button(role: .destructive) {
                            removeWithUndo(m.id, label: "Moment deleted") { PeopleStore.deleteMoment(m, of: person, in: context) }
                        } label: { Label("Delete", systemImage: "trash") }.accessibilityIdentifier("MomentDelete")
                    }
                }
                .overlay { RoundedRectangle(cornerRadius: 16).stroke(Theme.accent, lineWidth: 1.5).opacity(open ? 1 : 0) }
                .animation(Motion.animation(Motion.snap, reduce: reduce), value: open)
                .id(m.id)
                .transition(tr(.scale(scale: 0.96).combined(with: .opacity)))
            }
        }
    }

    private func header(_ s: String) -> some View {
        Text(s.uppercased()).font(Theme.mono(11)).tracking(0.6).foregroundStyle(Theme.inkMuted).accessibilityLabel(s)
    }
}

/// "Last talked" wording that never shows a day nobody gave. A year / month meeting is stored in `lastContacted` as the end of
/// that period (or the day it was added, when that came first), so it reads at the moment's own precision, unless a full-dated
/// moment or the "talked today" mark really is on that day.
enum LastTalked {
    /// The date to show: the partial moment date ("2023", "2023-12") that `last` stands for, else `last` itself.
    static func shown(_ last: String, moments: [String], mark: String?) -> String {
        if mark == last || moments.contains(where: { $0.prefix(10) == last }) { return last }
        return moments.filter { ($0.count == 4 || $0.count == 7) && last.hasPrefix($0) }.max { $0.count < $1.count } ?? last
    }

    /// The profile line: "Today", "Yesterday", "Mar 5, 2026", "Dec 2023" or "2023".
    static func line(_ last: String, moments: [String], mark: String?, today: String = Capture.today()) -> String {
        let date = shown(last, moments: moments, mark: mark)
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard date.count == 10, let d = f.date(from: date), let now = f.date(from: today) else { return monthYear(date) }
        if date == today { return "Today" }
        if let before = Calendar.current.date(byAdding: .day, value: -1, to: now), date == f.string(from: before) { return "Yesterday" }
        f.dateFormat = "MMM d, yyyy"
        return f.string(from: d)
    }

    /// "2026-10-22" -> "Oct 2026"; a bare year stays a year.
    static func monthYear(_ iso: String) -> String {
        let p = iso.split(separator: "-")
        guard p.count >= 2, let m = Int(p[1]), (1...12).contains(m) else { return iso }
        return "\(Calendar.current.shortMonthSymbols[m - 1]) \(p[0])"
    }
}

/// Identifiable wrapper so the sheet can open for a new date (nil) or an existing one.
private struct KeyDateSheet: Identifiable { let id = UUID(); let date: KeyDate? }

// Minimal wrapping row for tag chips.
private struct FlowLayout: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? 300, subviews).size
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (s, p) in zip(subviews, arrange(b.width, subviews).points) { s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(_ w: CGFloat, _ subs: Subviews) -> (size: CGSize, points: [CGPoint]) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, pts: [CGPoint] = []
        for s in subs {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > w, x > 0 { x = 0; y += row + spacing; row = 0 }
            pts.append(CGPoint(x: x, y: y)); x += sz.width + spacing; row = max(row, sz.height)
        }
        return (CGSize(width: w, height: y + row), pts)
    }
}

/// One-line field for adding a tag / to-do in place: Return saves, leaving it saves if there's text.
private struct InlineField: View {
    let placeholder: String
    let size: CGFloat
    let onDone: (String?) -> Void
    @State private var text = ""
    @State private var done = false
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text).font(Theme.font(size)).foregroundStyle(Theme.ink)
            .focused($focused).submitLabel(.done)
            .onAppear { focused = true }
            .onSubmit(finish)
            .onChange(of: focused) { _, on in if !on { finish() } }
            .onChange(of: text) { _, t in if t.count > 80 { text = String(t.prefix(80)) } }
    }

    private func finish() {
        guard !done else { return }
        done = true
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        onDone(t.isEmpty ? nil : t)
    }
}

/// A moment's note. A voice note "plays": the transcript fills in along a waveform (no audio is kept, as on the web).
private struct VoiceNote: View {
    let transcript: String
    let seconds: Int?
    @State private var at = 0 // bars played
    @State private var playing = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private static let wave = (0..<40).map { 4 + Double(($0 * 7) % 11) * 1.6 }

    var body: some View {
        if let seconds, seconds > 0 {
            let words = transcript.split(separator: " ")
            let said = at >= Self.wave.count ? words.count : at * words.count / Self.wave.count
            VStack(alignment: .leading, spacing: 10) {
                (Text(words.prefix(said).joined(separator: " ") + (said > 0 ? " " : "")).foregroundStyle(Theme.ink)
                    + Text(words.dropFirst(said).joined(separator: " ")).foregroundStyle(at == 0 ? Theme.ink : Theme.inkMuted.opacity(0.5)))
                    .font(Theme.font(14)).frame(maxWidth: .infinity, alignment: .leading)
                    .animation(reduce ? nil : .easeOut(duration: 0.12), value: said)
                HStack(spacing: 10) {
                    Button {
                        if !playing, at >= Self.wave.count { at = 0 }
                        withAnimation(Motion.animation(Motion.snap, reduce: reduce)) { playing.toggle() }
                    } label: {
                        Image(systemName: playing ? "pause.fill" : "play.fill").font(Theme.font(12)).foregroundStyle(.white)
                            .contentTransition(reduce ? .identity : .symbolEffect(.replace))
                            .frame(width: 32, height: 32).background(Theme.night, in: .circle).hitArea(6, 6)
                    }
                    .buttonStyle(PressStyle(scale: 0.9)).accessibilityLabel(playing ? "Pause voice note" : "Play voice note")
                    HStack(spacing: 2) {
                        ForEach(Self.wave.indices, id: \.self) { i in
                            Capsule().fill(i < at ? Theme.ink : Theme.inkMuted.opacity(0.3)).frame(width: 2.5, height: Self.wave[i])
                                .animation(reduce ? nil : .linear(duration: 0.14), value: at)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).accessibilityHidden(true)
                    Text("\(seconds / 60):\(String(format: "%02d", seconds % 60))").font(Theme.font(12)).foregroundStyle(Theme.inkMuted)
                }
            }
            .task(id: playing) {
                while playing, at < Self.wave.count {
                    try? await Task.sleep(for: .milliseconds(140))
                    if Task.isCancelled { return }
                    at += 1
                }
                playing = false
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                Text("Typed note").font(Theme.font(12)).foregroundStyle(Theme.inkMuted)
                Text("“\(transcript)”").font(Theme.font(14)).foregroundStyle(Theme.ink)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

// MARK: Read-only pieces, shared with the onboarding demos (no store, no actions).

/// Where the pinned banner is between expanded and collapsed.
struct HeroPin {
    static let bar: CGFloat = 56 // the row with the buttons
    static let under: CGFloat = 18 // room under the buttons before the colour ends
    var height: CGFloat // expanded; 0 until measured
    var top: CGFloat // top safe area
    var scrolled: CGFloat
    var travel: CGFloat { max(height - top - Self.bar - Self.under, 1) }
    /// How far the bottom edge has come up: 1:1 with the scroll, so it stays on the page's edge.
    var lift: CGFloat { height == 0 ? 0 : min(max(scrolled, 0), travel) }
    var progress: CGFloat { lift / travel }
}

/// Letting go part way finishes the banner: back to expanded or on to collapsed.
private struct SnapBanner: ScrollTargetBehavior {
    let travel: CGFloat
    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        let y = target.rect.minY
        if y > 0, y < travel { target.rect.origin.y = y < travel / 2 ? 0 : travel }
    }
}

/// The dark hero: blob colours, ringed avatar, name, details, "Met ..." line. With a `pin` it shrinks into the top bar.
struct ProfileHero: View {
    let id: String
    let name: String
    let subtitle: String
    let met: String
    var pin: HeroPin? = nil
    var avatarSize: CGFloat = 88
    var topInset: CGFloat = 118
    var dim = 1.0 // text opacity (onboarding demo fades it)
    var avatarSaturation = 1.0
    var rounded = false // all four corners (the onboarding card floats); the profile page runs under the status bar, so only the bottom
    @State private var nameBox = CGRect.zero // where the name sits when expanded
    @State private var width: CGFloat = 0
    var body: some View {
        let blob = Blobs.blob(for: id)
        let p = pin?.progress ?? 0, lift = pin?.lift ?? 0
        let moving = pin != nil && nameBox.width > 0
        let title = Text(name).font(Theme.font(20, .medium)).foregroundStyle(.white)
        // Figma "Profile Top": 233 pt tall, avatar left, name and details beside it
        HStack(spacing: 16) {
            Avatar(id: id, size: avatarSize).saturation(avatarSaturation)
                .scaleEffect(1 - 0.5 * p, anchor: .bottomTrailing).opacity(1 - 2 * p) // gone before it reaches the back button
            VStack(alignment: .leading, spacing: 6) {
                title.opacity(moving ? 0 : 1).accessibilityHidden(moving) // keeps the name's room
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("hero")) } action: { nameBox = $0 }
                Group {
                    Text(subtitle).font(Theme.font(13)).foregroundStyle(.white.opacity(0.85))
                    Text(met).font(Theme.font(13)).foregroundStyle(Theme.ground300)
                }
                .opacity(1 - 2 * p)
            }
            .opacity(dim)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22).padding(.top, topInset).padding(.bottom, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .coordinateSpace(.named("hero"))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .offset(y: -lift) // everything rides up with the bottom edge
        .frame(height: pin.flatMap { $0.height > 0 ? $0.height - lift : nil }, alignment: .top)
        .overlay(alignment: .topLeading) {
            if let pin, moving {
                // the name travels from beside the avatar to the middle of the bar, clear of both buttons
                let end = min(0.8, (width - 128) / nameBox.width)
                let to = CGPoint(x: width / 2, y: pin.top + HeroPin.bar / 2)
                title.frame(width: nameBox.width, height: nameBox.height, alignment: .leading)
                    .scaleEffect(1 + (end - 1) * p)
                    .position(x: nameBox.midX + (to.x - nameBox.midX) * p, y: nameBox.midY + (to.y - nameBox.midY) * p)
            }
        }
        .background {
            ZStack {
                Color(hex: blob.base)
                Circle().fill(Color(hex: blob.mid)).frame(width: 220).blur(radius: 23).offset(x: -110, y: -50)
                Circle().fill(Color(hex: blob.accent)).frame(width: 200).blur(radius: 23).offset(x: 140, y: 0)
                Circle().fill(Color(hex: blob.deep)).frame(width: 220).blur(radius: 23).offset(x: -120, y: 70)
            }
            .clipped()
        }
        .clipShape(UnevenRoundedRectangle(topLeadingRadius: rounded ? 28 : 0, bottomLeadingRadius: 28, bottomTrailingRadius: 28, topTrailingRadius: rounded ? 28 : 0))
    }
}

struct ProfileChip: View {
    let text: String
    var ghost = false
    var button = false // tappable: 32 pt drawn, 44 pt with `hitArea`
    var body: some View {
        Text(text).font(Theme.font(12, .medium)).foregroundStyle(Theme.inkMuted)
            .padding(.horizontal, button ? 12 : 10).padding(.vertical, button ? 9 : 5)
            .background(ghost ? Color.clear : Theme.pressed, in: .capsule)
            .overlay { if ghost { Capsule().stroke(Theme.inkMuted.opacity(0.3), lineWidth: 1) } }
    }
}

/// The summary card with its story and tags, read-only.
struct ProfileSummaryCard: View {
    let story: String
    let tags: [String]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(story).font(Theme.font(15)).foregroundStyle(Theme.ink)
            WrapLayout(spacing: 6, lineSpacing: 6) { ForEach(tags, id: \.self) { ProfileChip(text: $0) } }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).glass(20)
    }
}

/// A to-do row's content: check ring and text.
struct TodoRowLabel: View {
    let text: String
    let done: Bool
    var bounce = true
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(Theme.font(17))
                .foregroundStyle(done ? Theme.ink : Theme.inkMuted.opacity(0.75))
                .symbolEffect(.bounce, value: bounce ? done : false)
            Text(text).strikethrough(done).font(Theme.font(15)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .opacity(done ? 0.45 : 1).padding(.horizontal, 16).padding(.vertical, 14).contentShape(.rect)
    }
}

/// A moment row's header: day label, title, chevron.
struct MomentRowLabel: View {
    let date: String
    let title: String
    var open = false
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(date).font(Theme.font(12)).foregroundStyle(Theme.inkMuted)
                Text(title).font(Theme.font(15, .medium)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right").font(Theme.font(13, .semibold)).foregroundStyle(Theme.inkMuted)
                .rotationEffect(.degrees(open ? 90 : 0))
        }
        .contentShape(.rect)
    }
}
