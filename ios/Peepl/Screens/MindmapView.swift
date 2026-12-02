import SwiftUI
import SwiftData

struct MindmapView: View {
    @Environment(Nav.self) private var nav
    @Environment(\.colorScheme) private var scheme
    @Query(sort: \Person.id) private var allPeople: [Person]
    private var people: [Person] {
        // "View connections" shows everyone, so the person's links are all there
        guard nav.focus == nil, let f = nav.showFilter else { return allPeople }
        let ids = Set(f.ids); return allPeople.filter { ids.contains($0.id) }
    }
    private let model = MindmapModel.shared
    @State private var groupBy = MindmapModel.shared.groupBy
    @State private var paused = false
    @State private var size = CGSize.zero
    @State private var selectedId: String?
    @State private var lastMagnification = 1.0
    @State private var pinching = false   // true for the whole pinch, so a finger landing mid-pinch can't restart pan or the zoom baseline
    @State private var pillWidth: CGFloat = 0
    @State private var limitHits = 0
    @State private var plops = 0
    @Environment(\.modelContext) private var context
    @State private var pressTask: Task<Void, Never>?
    @State private var pressed = false           // this touch became a long press: its lift is not a tap
    @State private var menuPerson: Person?
    @State private var deleting: Person?
    @State private var mutualFor: Person?
    @Environment(\.accessibilityReduceMotion) private var reduce

    private func sync() {
        model.sync(ids: people.map(\.id), pairs: MindmapMath.links(people.map { ($0.id, $0.knows) }),
                   scores: people.map { ($0.id, max(1, $0.moments.count) + MindmapMath.auraDepth(closeness: $0.closeness, lastContacted: $0.lastContacted)) },
                   initials: Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0.initials) }),
                   groupKeys: Dictionary(uniqueKeysWithValues: people.map { ($0.id, GroupKeys(city: $0.livesNow.city, met: $0.met.city, job: $0.profession)) }),
                   weak: Set(people.flatMap { p in p.weakKnows.map { MindmapMath.pairKey(p.id, $0) } }))
        selectedId = model.selected
        paused = false
        focusNav()
    }

    /// People saved in Add play their plop once nothing covers the map (Add closed), not when they are inserted under it.
    private func consumeAdded() {
        guard nav.layers.isEmpty, !nav.justAdded.isEmpty else { return }
        model.plop(nav.justAdded, now: Date.timeIntervalSinceReferenceDate)
        nav.justAdded = []; plops += 1; paused = false
    }

    /// A profile's "View connections": select them like a tap, after a beat so a rebuilt graph has spread out first.
    private func focusNav() {
        guard let id = nav.focus?.id else { return }
        model.focus = nil; model.select(id); selectedId = id; paused = false
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            // a map opened for the first time is still spreading out: wait (3 s at most) or the view lands beside them
            for _ in 0..<25 where model.graph.alpha > 0.05 { paused = false; try? await Task.sleep(for: .milliseconds(100)) }
            if nav.focus?.id == id { model.flyTo(id, size: size); paused = false }
        }
    }

    var body: some View {
        ZStack {
            map
            VStack { HStack { MindmapFilters(selection: $groupBy); Spacer() }.padding(.horizontal, 16).padding(.top, 64); Spacer() }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: menuPerson?.id)
        .confirmationDialog(menuPerson?.name ?? "", isPresented: Binding(get: { menuPerson != nil }, set: { if !$0 { menuPerson = nil } }), titleVisibility: .visible) {
            if let p = menuPerson {
                Button("Add mutual") { Task { try? await Task.sleep(for: .milliseconds(450)); mutualFor = p } }
                Button("Delete person", role: .destructive) { Task { try? await Task.sleep(for: .milliseconds(450)); deleting = p } }
            }
        }
        .deleteDialog($deleting, everyone: allPeople)
        .mutualDialog($mutualFor, everyone: allPeople)
        .sensoryFeedback(.selection, trigger: selectedId)
        .sensoryFeedback(.selection, trigger: groupBy)
        .sensoryFeedback(.impact(weight: .light), trigger: limitHits)
        .sensoryFeedback(.impact(weight: .light), trigger: plops)
        .onChange(of: nav.layers) { consumeAdded() }
        .onChange(of: groupBy) { _, g in model.setGroupBy(g); selectedId = nil; paused = false }
    }

    private var map: some View {
        GeometryReader { geo in
            ZStack {
                if people.isEmpty {
                    EmptyPeople().frame(maxWidth: .infinity, maxHeight: .infinity) // GeometryReader tops its content; centre it
                } else {
                    TimelineView(.animation(paused: paused)) { tl in
                        ZStack {
                            Canvas { ctx, sz in draw(&ctx, sz, now: tl.date.timeIntervalSinceReferenceDate) }
                                .contentShape(Rectangle())
                                .gesture(drag.simultaneously(with: pinch))
                                // the graph is drawn, so VoiceOver gets one element per person; activating one selects them like a tap
                                .accessibilityElement(children: .contain)
                                .accessibilityLabel("Mindmap of \(people.count) people")
                                .accessibilityChildren {
                                    ForEach(people) { p in
                                        Rectangle().accessibilityLabel(p.name).accessibilityValue(p.subtitle).accessibilityAddTraits(.isButton)
                                            .accessibilityAction { model.focus = nil; model.select(p.id); selectedId = p.id; paused = false }
                                    }
                                }
                            if let id = selectedId, let person = people.first(where: { $0.id == id }),
                               let at = model.place(id, size: size) {
                                // top-anchored: 14 pt under the disc, ~52 pt tall pill
                                MindmapPill(person: person).id(person.id).fixedSize()
                                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { pillWidth = $0 }
                                    // keep the whole pill on screen (16 pt margin)
                                    .position(x: min(max(at.p.x, pillWidth / 2 + 16), size.width - pillWidth / 2 - 16), y: at.p.y + at.r + 14 + 26)
                                    .transition(.opacity)
                            }
                        }
                        .animation(Motion.animation(Motion.pop, reduce: reduce), value: selectedId)
                    }
                }
            }
            .onAppear { size = geo.size; sync(); consumeAdded() }
            .onChange(of: geo.size) { _, n in size = n; paused = false }
            .onChange(of: people.map(\.id) + people.flatMap(\.knows) + people.flatMap(\.weakKnows)) { sync() }
            // edits: initials (name) and group values (city / met at / job)
            .onChange(of: people.flatMap { [$0.name, $0.livesNow.city, $0.met.city, $0.profession] }) { sync() }
            .onChange(of: nav.focus?.id) { focusNav() }
        }
        .ignoresSafeArea()
    }

    private func startsAtEdge(_ v: DragGesture.Value) -> Bool { v.startLocation.x < RootView.edgeWidth || v.startLocation.x > size.width - RootView.edgeWidth }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                if !pinching, !startsAtEdge(v) { model.touchMoved(v.location, size: size) }
                paused = false
                if pressTask == nil, !pinching, !startsAtEdge(v) { // hold still on someone: their menu
                    pressTask = Task {
                        try? await Task.sleep(for: .milliseconds(500))
                        guard !Task.isCancelled, !pinching, model.touchTravel <= 6, let id = model.hit(v.startLocation, size: size),
                              let p = people.first(where: { $0.id == id }) else { return }
                        pressed = true; model.cancelTouch(); menuPerson = p
                    }
                }
            }
            .onEnded { v in
                pressTask?.cancel(); pressTask = nil
                if pressed { pressed = false; return }
                if startsAtEdge(v) { return } // a swipe in from the screen edge switches tabs (Shell); it must not pan the map
                if let tap = model.touchEnded(v.location, size: size) { selectedId = tap }
                paused = false
            }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                if !pinching { pinching = true; model.pinchBegan(); lastMagnification = 1 }
                let a = CGPoint(x: v.startAnchor.x * size.width, y: v.startAnchor.y * size.height)
                model.zoom(at: a, factor: v.magnification / lastMagnification, size: size)
                lastMagnification = v.magnification
                limitHits = model.limitHits
                paused = false
            }
            .onEnded { _ in pinching = false; lastMagnification = 1; model.settle(size); paused = false }
    }

    private func draw(_ ctx: inout GraphicsContext, _ sz: CGSize, now: TimeInterval) {
        let t0 = CACurrentMediaTime()
        model.frame(now: now, size: sz)
        if model.settled { DispatchQueue.main.async { paused = true } }
        let m = model, k = m.k
        let nodes = m.graph.nodes
        let pad = 130.0 * k
        let pos = nodes.indices.map { m.drawnPosition($0, size: sz) }
        let screen = CGRect(origin: .zero, size: sz).insetBy(dx: -pad, dy: -pad)

        ctx.fill(Path(CGRect(origin: .zero, size: sz)), with: .color(Theme.mapGround))
        drawOrbs(&ctx, m)
        let sel = m.selected != nil, focus = m.focus, reduceM = m.reduceMotion
        var linkNo: [String: Int] = [:]   // which of a new person's links this is, for the staggered draw-in
        for l in m.graph.links {
            let a = nodes[l.a], b = nodes[l.b], pa = pos[l.a], pb = pos[l.b]
            guard screen.contains(pa) || screen.contains(pb) else { continue }
            var from = pa, to = pb, plopAlpha = 1.0
            // no allocation per link per frame unless somebody is plopping in (born is empty almost always)
            let newest: (String, MindmapModel.Born)? = m.born.isEmpty ? nil : [(a.id, m.born[a.id]), (b.id, m.born[b.id])].compactMap { id, bn in bn.map { (id, $0) } }.max { $0.1.t < $1.1.t }
            if let (id, bn) = newest {
                let n = linkNo[id, default: 0]; linkNo[id] = n + 1
                let lk = Plop.link(age: now - bn.t, index: n, full: bn.full, reduce: reduceM)
                if id == b.id { from = pb; to = pa }   // the trim grows from the new person's end
                to = CGPoint(x: from.x + (to.x - from.x) * lk.trim, y: from.y + (to.y - from.y) * lk.trim); plopAlpha = lk.alpha
            }
            var path = Path(); path.move(to: from); path.addLine(to: to)
            let solid = !a.group.isEmpty && a.group == b.group && a.group != MindmapMath.other
            let near = sel && m.depth[a.id] != nil && m.depth[b.id] != nil
            let dimmed = focus != nil && (a.group != focus || b.group != focus)
            ctx.opacity = (dimmed ? 0.08 : near ? 1 : 1 - 0.92 * m.selFade) * plopAlpha
            if m.weak.contains(MindmapMath.pairKey(a.id, b.id)) {
                ctx.opacity *= 0.55
                ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: near ? 2 : 1, lineCap: .round, dash: [0.5, 4]))
                continue
            }
            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: near ? 3.2 : 1, dash: solid ? [] : [4, 3]))
        }

        let ini = MindmapMath.initialsOpacity(k: k, fitK: m.fitK)
        for (i, n) in nodes.enumerated() {
            let p = pos[i]
            guard screen.contains(p) else { continue }
            let r = m.radii[n.id] ?? 8
            let d = m.depth[n.id]
            let look = m.born[n.id].map { Plop.look(age: now - $0.t, full: $0.full, reduce: reduceM) }
            ctx.opacity = m.dots[i].op * (look?.opacity ?? 1)
            let s = look?.scale ?? 1, dr0 = MindmapMath.disc(r) * k
            let dr = dr0 * s, dotR = MindmapMath.dot(r) * k * s
            for ring in look?.rings ?? [] {
                let rr = dr0 * ring.radius
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: rr * 2, height: rr * 2)), with: .color(Theme.night.opacity(0.3 * ring.alpha)), lineWidth: 2)
            }
            let disc = Path(ellipseIn: CGRect(x: p.x - dr, y: p.y - dr, width: dr * 2, height: dr * 2))
            // 50% white x 60% layer opacity, folded into the colors (a layer per disc costs an offscreen pass each)
            ctx.fill(disc, with: .radialGradient(
                Gradient(stops: [.init(color: .white.opacity(0.3), location: 0), .init(color: .white.opacity(0.3), location: 0.55), .init(color: .white.opacity(0.6), location: 1)]),
                center: p, startRadius: 0, endRadius: dr))
            let dot = Path(ellipseIn: CGRect(x: p.x - dotR, y: p.y - dotR, width: dotR * 2, height: dotR * 2))
            if d == 0 { ctx.stroke(Path(ellipseIn: CGRect(x: p.x - dr - 2, y: p.y - dr - 2, width: dr * 2 + 4, height: dr * 2 + 4)), with: .color(.white.opacity(0.5)), lineWidth: 4) }
            ctx.fill(dot, with: .color(.white))
            ctx.stroke(dot, with: .color(.black.opacity(0.08)), lineWidth: 0.5)
            if ini > 0, let text = m.initials[n.id] {
                ctx.draw(Text(text).font(Theme.font(dotR, .semibold)).foregroundColor(.black.opacity(0.24 * ini)), at: p)
            }
        }
        for g in m.ovals.keys {
            guard let r = m.labelRect(g, size: sz) else { continue }
            ctx.opacity = (focus != nil && focus != g ? 0.2 : 1) * m.labelOp
            ctx.draw(Text(g).font(Theme.font(13, .medium)).tracking(-0.52).foregroundColor(Theme.ink.opacity(0.7)), at: CGPoint(x: r.midX, y: r.midY))
        }
        ctx.opacity = 1
        m.addDraw(ms: (CACurrentMediaTime() - t0) * 1000)
    }

    /// Each orb as a radial gradient from its color to clear, shaped like a gaussian-blurred ellipse (no blur filter).
    private func drawOrbs(_ ctx: inout GraphicsContext, _ m: MindmapModel) {
        for (i, o) in m.orbCur.enumerated() where o.op > 0.003 {
            let c = Color(hex: MindmapModel.aura[i % MindmapModel.aura.count].color)
            let cr = 2 * o.blur / MindmapModel.orbBase            // blur sigma / half-size, the same on both axes
            let ext = 1 + 2.5 * cr, edge = 1 / ext, sigma = cr * edge
            let stops = (0...12).map { j -> Gradient.Stop in
                let u = Double(j) / 12
                return .init(color: c.opacity(j == 12 ? 0 : 0.5 * erfc((u - edge) / (sigma * 2.0.squareRoot()))), location: u)
            }
            var g = ctx
            g.opacity = o.op * (scheme == .dark ? 0.45 : 1)
            g.translateBy(x: o.x, y: o.y); g.scaleBy(x: o.w / 2 * ext, y: o.h / 2 * ext)
            g.fill(Path(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2)), with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: 1))
        }
    }
}
