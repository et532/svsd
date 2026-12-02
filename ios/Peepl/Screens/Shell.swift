import SwiftUI
import SwiftData

enum Layer: Hashable {
    case add(mutualOf: String?), find(voice: Bool = false), profile(String /* person id */)
}

/// Find's "Show all N in your list / on the mindmap": the list and mindmap show only these people until cleared.
struct PeopleFilter: Equatable { var ids: [String]; var label: String }

@Observable final class Nav {
    /// Each pushed screen gets a fresh key, so a screen opened while the last one is still sliding out never inherits its state
    /// (a profile swiped away keeps its off-screen drag offset; reused, the new profile was invisible and the page stayed receded).
    var layers: [Layer] = [] {
        didSet {
            if keys.count > layers.count { keys.removeLast(keys.count - layers.count) }
            while keys.count < layers.count { serial += 1; keys.append(serial) }
        }
    }
    private(set) var keys: [Int] = []
    private var serial = 0
    var showFilter: PeopleFilter?
    var tab: Tab = .connections // here so Find can say "in your list" / "on the mindmap"
    /// A profile's "View connections": who the mindmap focuses, with a "← Name" pill back to them at the scroll they left.
    var focus: (id: String, name: String, scroll: CGFloat)?
    /// Set only by that pill: the offset the profile it reopens takes as it appears.
    @ObservationIgnored private var restore: (id: String, scroll: CGFloat)?
    /// A moment that was just logged from Add: their profile opens with it expanded.
    var fresh: String?
    var toast: String?
    /// People saved in Add since the mindmap last showed them; it plops them in once Add is closed (ONBOARDING.md 6e).
    var justAdded: [String] = []
    /// Onboarding replay from Settings is open (no tips meanwhile), and whether Connections shows "Reach out" (for its tip).
    var replaying = false
    var reachOutVisible = false
    /// Where Add / Find grow from (set by the ask bar before push).
    var revealOrigin = UnitPoint(x: 0.5, y: 0.95)
    /// Where Add / Find collapse to on close: the X button's centre (set by the open layer).
    var closeOrigin = UnitPoint(x: 0.1, y: 0.1)
    /// How far the top profile's edge swipe has gone (0...1), so the page under it follows the finger.
    var dragProgress: CGFloat = 0
    private var toastTask: Task<Void, Never>?
    /// Push key -> the global frame that profile grew out of; it shrinks back there when it closes.
    var growFrom: [Int: CGRect] = [:]
    /// The layers' container in global coordinates (grow frames are global, the transition draws in the container's space).
    @ObservationIgnored var hostFrame = CGRect.zero
    /// Opens a profile growing out of `frame` (the row or card that was tapped).
    func open(_ id: String, from frame: CGRect) {
        push(.profile(id))
        if frame.width > 0, layers.last == .profile(id), let k = keys.last { growFrom[k] = frame }
    }

    func push(_ l: Layer) { if layers.last != l { restore = nil; dragProgress = 0; layers.append(l) } } // a double tap must not stack the same screen twice
    /// Resigning in the same transaction as the removal makes the system keyboard slide down with the layer's shrink, not after it.
    func pop() { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil); _ = layers.popLast() }
    func replaceTop(_ l: Layer) {
        if layers.isEmpty { layers.append(l); return }
        layers[layers.count - 1] = l
        // a fresh key, or the new screen is the old view in place and keeps Add's circle clip (a sliver cut off the profile banner's corner)
        serial += 1; keys[keys.count - 1] = serial
    }
    func viewConnections(_ p: Person, scroll: CGFloat = 0) { layers = []; tab = .mindmap; focus = (p.id, p.firstName, scroll) }
    func backToFocus() {
        guard let f = focus else { return }
        focus = nil
        push(.profile(f.id))
        restore = (f.id, f.scroll)
    }
    /// Where `id`'s profile should open, once; nil = at the top.
    func takeScroll(_ id: String) -> CGFloat? {
        guard let r = restore, r.id == id else { return nil }
        restore = nil
        return r.scroll
    }
    /// A person is being deleted: nothing may still point at them.
    func forget(_ id: String) {
        layers.removeAll { $0 == .profile(id) }
        if focus?.id == id { focus = nil }
        if restore?.id == id { restore = nil }
        showFilter?.ids.removeAll { $0 == id }
        if showFilter?.ids.isEmpty == true { showFilter = nil }
    }
    /// People whose delete was undone before their profile finished closing (ProfileView deletes on disappear).
    @ObservationIgnored var undoneDeletes: Set<String> = []
    /// Set while the toast offers Undo; tapping it runs this.
    var undo: (() -> Void)?
    /// The delete whose Undo toast is showing: hidden already, really deleted by `commitPending`.
    private var pending: (commit: () -> Void, restore: () -> Void)?
    /// Test hook; nil = 5 s (10 s with VoiceOver on).
    var toastDuration: Duration? = UserDefaults.standard.integer(forKey: "PeeplToastSeconds") > 0 ? .seconds(UserDefaults.standard.integer(forKey: "PeeplToastSeconds")) : nil // UI tests: -PeeplToastSeconds 60

    func say(_ text: String, undo: (() -> Void)? = nil) {
        commitPending() // a new toast replaces the old one, so the old delete is over
        toast = text
        self.undo = undo
        toastTask?.cancel()
        let d = toastDuration ?? (undo == nil ? .seconds(2) : .seconds(UIAccessibility.isVoiceOverRunning ? 10 : 5))
        toastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: d)
            if !Task.isCancelled { self?.toast = nil; self?.undo = nil; self?.commitPending() }
        }
    }
    /// `hide` makes the UI skip the item (nothing is removed yet); `commit` really deletes it when the toast ends, another delete starts
    /// or the app goes to background; `restore` unhides it. If the app is killed first the item is still stored, so it comes back.
    func deleteWithUndo(label: String, hide: () -> Void, commit: @escaping () -> Void, restore: @escaping () -> Void) {
        commitPending()
        hide()
        say(label, undo: { [weak self] in self?.pending = nil; self?.toast = nil; self?.undo = nil; self?.toastTask?.cancel(); restore() })
        pending = (commit, restore)
    }
    func commitPending() { let p = pending; pending = nil; p?.commit() }
}

struct RootView: View {
    @Environment(\.modelContext) private var context
    @State private var nav = Nav()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var depth: CGFloat { nav.layers.last?.isProfile == true ? 1 - nav.dragProgress : 0 }

    @State private var showSettings = false
    /// Tab swipe: the finger's sideways travel, and whether both pages are mounted (during a swipe and its settle) so the next
    /// page really slides in from its side instead of appearing.
    @State private var tabDrag: CGFloat = 0
    @State private var bothPages = false
    @State private var settleTask: Task<Void, Never>?
    static let edgeWidth: CGFloat = 32 // the swipe strips at both screen edges; nothing under them can be tapped
    private var screenW: CGFloat { UIScreen.main.bounds.width }
    private func other(_ t: Tab) -> Tab { t == .mindmap ? .connections : .mindmap }
    private func pageOffset(_ t: Tab) -> CGFloat { (t == nav.tab ? 0 : t == .mindmap ? -screenW : screenW) + tabDrag }
    @ViewBuilder private func page(_ t: Tab) -> some View {
        switch t {
        case .mindmap: MindmapView()
        case .connections: ConnectionsView(intro: !bothPages) // no stagger while it slides in
        }
    }
    /// Switch tabs with both pages mounted so the old one slides out and the new one in.
    private func slide(to t: Tab, dragged: Bool = false) {
        guard t != nav.tab else { return }
        nav.focus = nil
        settleTask?.cancel()
        bothPages = true
        let go = {
            withAnimation(Motion.animation(Motion.smooth, reduce: reduce)) { nav.tab = t; tabDrag = 0 }
            settleTask = Task { try? await Task.sleep(for: .milliseconds(650)); if !Task.isCancelled { bothPages = false } }
        }
        if dragged { go() } else { DispatchQueue.main.async(execute: go) } // one frame to mount the other page first
    }
    private var pages: some View {
        ZStack {
            ForEach(bothPages ? [nav.tab, other(nav.tab)] : [nav.tab], id: \.self) { t in
                page(t).offset(x: pageOffset(t)).transition(.opacity)
            }
        }
        .animation(Motion.animation(Motion.smooth, reduce: reduce), value: nav.tab)
    }
    @ViewBuilder private var edgeStrips: some View {
        if nav.layers.isEmpty && !showOnboarding {
            HStack {
                Color.clear.frame(width: Self.edgeWidth).contentShape(Rectangle()).gesture(edgeSwipe(.mindmap))
                Spacer(minLength: 0).allowsHitTesting(false)
                Color.clear.frame(width: Self.edgeWidth).contentShape(Rectangle()).gesture(edgeSwipe(.connections))
            }
            .accessibilityHidden(true)
        }
    }
    private func edgeSwipe(_ side: Tab) -> some Gesture { // side: the tab this edge brings in
        DragGesture(minimumDistance: 6, coordinateSpace: .global)
            .onChanged { v in
                guard nav.layers.isEmpty, !showOnboarding, nav.tab != side else { return }
                if !bothPages { guard abs(v.translation.width) > abs(v.translation.height) else { return }; settleTask?.cancel(); bothPages = true }
                tabDrag = side == .mindmap ? min(max(0, v.translation.width), screenW) : max(min(0, v.translation.width), -screenW)
            }
            .onEnded { v in
                guard nav.layers.isEmpty, !showOnboarding, nav.tab != side, bothPages else { return }
                let dx = side == .mindmap ? v.translation.width : -v.translation.width
                let flick = side == .mindmap ? v.predictedEndTranslation.width : -v.predictedEndTranslation.width
                if dx > screenW * 0.33 || flick > screenW * 0.6 { slide(to: side, dragged: true) }
                else {
                    withAnimation(Motion.animation(Motion.smooth, reduce: reduce)) { tabDrag = 0 }
                    settleTask = Task { try? await Task.sleep(for: .milliseconds(450)); if !Task.isCancelled { bothPages = false } }
                }
            }
    }
    @State private var gate = OnboardingGate()
    @State private var onboardingDone = false
    @State private var coach = false
    @State private var tip: OnboardingState.Tip?
    @State private var tipTask: Task<Void, Never>?
    /// A beat after the screen settles, show the next tip that is due (once each, never two at a time).
    private func refreshTip() {
        guard tip == nil else { return }
        tipTask?.cancel()
        tipTask = Task {
            try? await Task.sleep(for: .milliseconds(700))
            let n = (try? context.fetchCount(FetchDescriptor<Person>())) ?? 0
            let c = OnboardingState.TipContext(people: n, mindmapTab: nav.tab == .mindmap, layersEmpty: nav.layers.isEmpty, replaying: nav.replaying,
                                               coachShowing: coach, onboardingShowing: showOnboarding, reachOutVisible: nav.reachOutVisible)
            guard !Task.isCancelled, tip == nil, let t = OnboardingState.tipToShow(c) else { return }
            OnboardingState.markTipSeen(t); tip = t
        }
    }
    private func maybeCoach() {
        let n = (try? context.fetchCount(FetchDescriptor<Person>())) ?? 0
        guard OnboardingState.shouldCoach(peopleCount: n, layersEmpty: nav.layers.isEmpty) else { return }
        UserDefaults.standard.set(true, forKey: OnboardingState.coachKey)
        coach = true
    }
    /// Decided in the first body, before the first frame, so the list never flashes under it.
    private var showOnboarding: Bool { !onboardingDone && gate.show(context) }
    var body: some View {
        ZStack {
            // page background lives outside the receding container, so it never scales, shifts or dims and reaches every edge
            Group {
                if nav.tab == .mindmap { Theme.mapGround } else { AuraBackground(light: true) }
            }
            .ignoresSafeArea().transition(.opacity)
            .animation(Motion.animation(Motion.smooth, reduce: reduce), value: nav.tab)
            // Depth: with a profile on top, everything under it recedes (Add / Find use the circle reveal instead).
            ZStack {
            pages
            VStack {
                HStack {
                    TopControls(tab: Binding(get: { nav.tab }, set: { slide(to: $0) }))
                    Spacer()
                    if nav.tab == .connections { SettingsButton { showSettings = true }.transition(.opacity) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16)
                Spacer()
            }
            .sheet(isPresented: $showSettings) { SettingsView().presentationDetents([.medium, .large]) }
            VStack { Spacer(); AskBar() }.ignoresSafeArea(edges: .bottom) // measured from the screen edge; also stays put under Add / Find instead of riding the keyboard
            }
            // swipe in from the left edge for Mindmap, from the right edge for Connections (only with nothing open on top). The strips sit
            // over the pages, so a swipe that starts there can't tap or open whoever is underneath; the page follows the finger.
            edgeStrips
            // the mindmap's orbs are drawn in its Canvas inside this container, so it must not scale or shift there (an edge would show); Connections' ground is separate
            // drawing only, as in GrowTransition: scaleEffect / offset are seen by layout, so the list and the ask bar's gradient
            // lost the bottom safe area the moment they moved and ended in a hard line above the home indicator
            .modifier(Recede(depth: reduce || nav.tab == .mindmap ? 0 : depth).ignoredByLayout())
            // dim with an overlay, not opacity, so the ground never shows through
            .overlay { Color.black.opacity(0.05 * depth).ignoresSafeArea().allowsHitTesting(false) }
            // covered by Add / Find / a profile: out of the accessibility tree, or VoiceOver (and UI tests' hit tests) reach the list through the layer
            .accessibilityHidden(!nav.layers.isEmpty)
            // by push key: the same profile can be on the stack twice (A -> B -> A), which a by-value id can't hold
            ForEach(Array(zip(nav.keys, nav.layers).enumerated()), id: \.element.0) { i, entry in
                let layer = entry.1
                LayerHost(layer: layer)
                    .transition(reduce ? .opacity : layer.isProfile ? (nav.growFrom[entry.0].map { AnyTransition(GrowTransition(from: $0.offsetBy(dx: -nav.hostFrame.minX, dy: -nav.hostFrame.minY), to: CGRect(origin: CGPoint(x: -nav.hostFrame.minX, y: -nav.hostFrame.minY), size: UIScreen.main.bounds.size))) } ?? .asymmetric(insertion: .opacity, removal: .move(edge: .trailing))) : AnyTransition.asymmetric(insertion: AnyTransition(RevealTransition(origin: nav.revealOrigin)), removal: AnyTransition(RevealTransition(origin: nav.closeOrigin))))
                    .zIndex(Double(i) + 1)
            }
            if showOnboarding {
                OnboardingFlow {
                    withAnimation(Motion.animation(Motion.smooth, reduce: reduce)) { onboardingDone = true }
                    Task { try? await Task.sleep(for: .milliseconds(400)); maybeCoach(); refreshTip() }
                }
                    .transition(.opacity).zIndex(900)
            }
            if let toast = nav.toast {
                VStack {
                    Spacer()
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.lime).symbolEffect(.bounce, value: toast)
                        Text(toast).foregroundStyle(.white).contentTransition(.opacity)
                        if let undo = nav.undo {
                            Button(action: undo) { Text("Undo").hitArea(8, 12) }.font(Theme.font(15, .semibold)).foregroundStyle(Theme.lime)
                                .padding(.leading, 6).accessibilityIdentifier("UndoButton").accessibilityLabel("Undo \(toast)")
                        }
                    }
                    .font(Theme.font(15, .medium))
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .background(Theme.night, in: .capsule)
                    .padding(.bottom, 90)
                }
                .transition(reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity).combined(with: .scale(scale: 0.92)))
                .zIndex(1000)
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { nav.hostFrame = $0 }
        .overlayPreferenceValue(CoachAnchorKey.self) { anchor in
            GeometryReader { g in
                if coach, let anchor {
                    let r = g[anchor]
                    TipCallout(title: "Add your first friend.", message: "Tap here, then talk off the top of your head about everything you know about them.") { coach = false }
                        .padding(.trailing, g.size.width - r.maxX).padding(.bottom, g.size.height - r.minY + 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                } else if let tip, let anchor {
                    let r = g[anchor]
                    TipCallout(message: tip.message, onDismiss: { self.tip = nil }, arrow: false)
                        .padding(.trailing, g.size.width - r.maxX).padding(.bottom, g.size.height - r.minY + 14)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: coach)
        .animation(.easeInOut(duration: 0.25), value: tip)
        .onChange(of: nav.layers.count) { coach = false; tip = nil; refreshTip() } // Add / Find / a profile opened (the button tap included), or closed
        .onChange(of: nav.tab) { tip = nil; refreshTip() }
        .onChange(of: nav.reachOutVisible) { refreshTip() }
        .onChange(of: nav.replaying) { tip = nil; refreshTip() }
        .simultaneousGesture(TapGesture().onEnded { coach = false; tip = nil })
        .animation(Motion.animation(Motion.layer, reduce: reduce), value: nav.layers)
        .animation(Motion.animation(Motion.pop, reduce: reduce), value: nav.toast)
        .sensoryFeedback(.selection, trigger: nav.tab)
        .sensoryFeedback(.impact(weight: .light), trigger: nav.layers.count)
        .sensoryFeedback(.success, trigger: nav.toast) { _, new in new != nil }
        .environment(nav)
        .onChange(of: scenePhase) { if scenePhase != .active { nav.commitPending() } }
        .task {
            Seed.loadIfEmpty(context)
            PeopleStore.repairLinks(in: context)
            PeopleStore.repairMetPlaces(in: context)
            if !showOnboarding { maybeCoach(); refreshTip() }
            if BackupReminder.shouldRemind(count: (try? context.fetchCount(FetchDescriptor<Person>())) ?? 0) { nav.say(BackupReminder.text) }
            #if DEBUG
            if UserDefaults.standard.string(forKey: "findQuery") != nil { nav.push(.find()) } // see FindView.preset
            #endif
        }
    }
}

/// The page under a profile steps back: scale 0.96 about its centre, no sideways move.
private struct Recede: GeometryEffect {
    var depth: CGFloat
    var animatableData: CGFloat { get { depth } set { depth = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let s = 1 - 0.04 * depth
        return ProjectionTransform(CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: (1 - s) * size.width / 2, ty: (1 - s) * size.height / 2))
    }
}

/// Remembers the launch-time onboarding decision, so later redraws (and people added meanwhile) do not change it.
private final class OnboardingGate {
    private var value: Bool?
    func show(_ context: ModelContext) -> Bool {
        if value == nil { value = OnboardingState.shouldShow(peopleCount: (try? context.fetchCount(FetchDescriptor<Person>())) ?? 0) }
        return value!
    }
}

private extension Layer {
    var isProfile: Bool { if case .profile = self { true } else { false } }
}

// Opaque full-screen host; later tasks replace the placeholder contents.
private struct LayerHost: View {
    let layer: Layer
    @Environment(Nav.self) private var nav
    @Environment(\.modelContext) private var context
    @State private var dragX: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var glyphShown = false // the X turns in as the reveal grows
    @State private var xCenter = CGPoint.zero // the X's centre in the host's own space, which is what CircleReveal resolves against
    @State private var hostSize = CGSize.zero
    private func syncOrigin() {
        guard hostSize.width > 0, hostSize.height > 0 else { return }
        nav.closeOrigin = UnitPoint(x: xCenter.x / hostSize.width, y: xCenter.y / hostSize.height)
    }
    @State private var edgeDrag = false // this drag began at the left edge and is mostly sideways

    var body: some View {
        ZStack(alignment: .topLeading) {
            if layer.isProfile { Theme.bg.ignoresSafeArea() } else { AuraBackground(light: false) }
            switch layer {
            case .profile(let id):
                if let p = try? context.fetch(FetchDescriptor<Person>(predicate: #Predicate { $0.id == id })).first {
                    ProfileView(person: p)
                } else {
                    Color.clear.onAppear { nav.layers.removeAll { $0 == layer } } // they were deleted: no dead end
                }
            case .add(let mutualOf): AddView(mutualOf: mutualOf)
            case .find(let voice): FindView(voice: voice)
            }
            if !layer.isProfile {
                Button { withAnimation(.easeOut(duration: 0.1)) { glyphShown = false }; nav.pop() } label: {
                    Image(systemName: "xmark").font(Theme.font(16, .semibold))
                        .foregroundStyle(Theme.ink)
                        .rotationEffect(.degrees(glyphShown || reduce ? 0 : -90)).opacity(glyphShown || reduce ? 1 : 0)
                        .frame(width: 44, height: 44).pastel(in: Circle())
                }
                // The dismiss shrinks into the X: set before the pop so the removal transition already has it.
                .onGeometryChange(for: CGPoint.self) { let f = $0.frame(in: .named("host")); return CGPoint(x: f.midX, y: f.midY) } action: { xCenter = $0; syncOrigin() }
                .onAppear { withAnimation(Motion.smooth.delay(0.15)) { glyphShown = true } }
                .buttonStyle(PressStyle(scale: 0.92)).padding(.leading, 16)
                .accessibilityLabel("Close").accessibilityIdentifier("Back")
            }
        }
        .coordinateSpace(name: "host")
        .onGeometryChange(for: CGSize.self) { $0.size } action: { hostSize = $0; syncOrigin() }
        .offset(x: dragX)
        // Swipe in from the left edge: the layer follows the finger and the page under it shows through.
        // Past 20% of the width it leaves; less, and it springs back.
        .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global).onChanged { v in
            if !edgeDrag, dragX == 0, v.startLocation.x < 28, v.translation.width > abs(v.translation.height) {
                edgeDrag = true
                if let k = nav.keys.last { nav.growFrom[k] = nil } // swiped away: it slides off, it doesn't shrink back into the row
            }
            if edgeDrag { dragX = max(0, v.translation.width); nav.dragProgress = min(1, dragX / UIScreen.main.bounds.width) }
        }.onEnded { v in
            guard edgeDrag else { return }
            edgeDrag = false
            let width = UIScreen.main.bounds.width
            if v.translation.width > width * 0.2 {
                withAnimation(.easeOut(duration: 0.2)) { dragX = width; nav.dragProgress = 1 } completion: { nav.pop(); nav.dragProgress = 0 }
            } else {
                withAnimation(.spring(duration: 0.3)) { dragX = 0; nav.dragProgress = 0 }
            }
        }, including: .all) // Add / Find close with the same edge swipe
    }
}
