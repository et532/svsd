import UIKit

enum GroupBy: String, CaseIterable {
    case none = "None", city = "City", met = "Met at", job = "Job"
    func value(_ k: GroupKeys) -> String {
        switch self { case .none: ""; case .city: k.city; case .met: k.met; case .job: k.job }
    }
}
struct GroupKeys { var city = "", met = "", job = "" }
/// A background orb on screen: center, size, blur (at the 400 base size, as the web) and opacity.
struct OrbState: Equatable { var x, y, w, h, blur, op: Double }

/// ONBOARDING.md 6e: how a new person "plops" in. Pure, so the timings and Reduce Motion are unit tested.
struct PlopLook: Equatable {
    struct Ring: Equatable { var radius: Double, alpha: Double }   // radius in disc radii
    var scale: Double, opacity: Double, rings: [Ring]
}
enum Plop {
    static let gap = 0.35, cap = 3, fadeTime = 0.2, ringTime = 0.7, ringDelay = 0.12, linkTime = 0.5, linkStagger = 0.1, nudgeReach = 1.6, nudgeMax = 10.0
    /// `age` is seconds since this person's turn began (negative: still queued). `full` is false past the cap of 3: those only fade.
    static func look(age: Double, full: Bool, reduce: Bool) -> PlopLook {
        let plain = !full || reduce
        guard age > 0 else { return PlopLook(scale: plain ? 1 : 0, opacity: 0, rings: []) }
        if plain { return PlopLook(scale: 1, opacity: min(1, age / fadeTime), rings: []) }
        let w = 2 * Double.pi / 0.5, z = 0.6, root = (1 - z * z).squareRoot(), wd = w * root   // spring: response 0.5 s, damping 0.6
        let scale = 1 - exp(-z * w * age) * (cos(wd * age) + z / root * sin(wd * age))
        let rings = [0, ringDelay].compactMap { d -> PlopLook.Ring? in
            let a = age - d
            guard a > 0, a < ringTime else { return nil }
            let p = a / ringTime
            return .init(radius: 1 + 1.2 * (1 - pow(1 - p, 3)), alpha: 1 - p)   // out to 2.2 x, ease-out, fading
        }
        return PlopLook(scale: scale, opacity: min(1, age / 0.1), rings: rings)
    }
    /// How much of link number `index` of the new person is drawn (trim from the new end) and how opaque it is.
    static func link(age: Double, index: Int, full: Bool, reduce: Bool) -> (trim: Double, alpha: Double) {
        if !full || reduce { return (1, max(0, min(1, age / fadeTime))) }
        return (max(0, min(1, (age - Double(index) * linkStagger) / linkTime)), 1)
    }
    /// The most a neighbour is pushed outward, in points: 10 beside the new disc, easing to 0 at 1.6 disc radii; none under Reduce Motion.
    static func nudge(distance: Double, discR: Double, reduce: Bool) -> Double {
        guard !reduce, discR > 0, distance < nudgeReach * discR else { return 0 }
        return nudgeMax * max(0, min(1, 1 - max(0, distance - discR) / ((nudgeReach - 1) * discR)))
    }
}

/// Per-frame mindmap state. A plain class on purpose: the Canvas reads it every frame without SwiftUI observing it.
final class MindmapModel {
    /// One model for the app, so layout, view and group-by survive a trip to the Connections tab.
    static let shared = MindmapModel()

    // src/lib/aura.ts
    static let aura: [(color: String, x: Double, y: Double, w: Double, h: Double)] = [
        ("d6347f", 86, 102, 414, 414), ("e8c22e", 322, 294, 386, 386),
        ("2f4fd0", 49, 487, 442, 586), ("ec5a32", 269.5, 701.5, 325, 325),
    ]
    static let orbBase = 400.0, groupBlur = 130.0, blendSeconds = 1.1

    /// An orb's own spot in the background; orbs past the four are spares for extra groups (invisible at home).
    static func orbHome(_ i: Int, _ w: Double, _ h: Double) -> OrbState {
        let o = aura[i % aura.count], s = w / 393
        return OrbState(x: o.x * s, y: o.y * h / 852, w: o.w * s, h: o.h * s, blur: 150 * orbBase / ((o.w * o.h).squareRoot() * s), op: i < aura.count ? 1 : 0)
    }
    static func ease(_ t: Double) -> Double { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
    static func mix(_ a: OrbState, _ b: OrbState, _ t: Double) -> OrbState {
        OrbState(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t, w: a.w + (b.w - a.w) * t,
                 h: a.h + (b.h - a.h) * t, blur: a.blur + (b.blur - a.blur) * t, op: a.op + (b.op - a.op) * t)
    }

    var graph = ForceGraph(ids: [], pairs: [])
    var weak = Set<String>()           // MindmapMath.pairKey of links the user only mentioned; drawn faint and dotted
    var radii: [String: Double] = [:]
    var x = 0.0, y = 0.0, k = 1.0      // view: offset from the screen center, scale
    var fitK = 1.0
    var touched = false                // set by gestures; stops the auto-fit
    var selected: String?
    private(set) var depth: [String: Int] = [:]   // selected 0, direct links 1; others absent
    var initials: [String: String] = [:]
    private var anim: (x: Double, y: Double, k: Double, rate: Double)?
    // touch state, kept here so the gesture callbacks don't invalidate SwiftUI
    private var touching = false, grab: Int?, travel = 0.0, lastTouch = CGPoint.zero
    private(set) var pinched = false
    private var signature = ""
    private var fitted = false
    // float / parallax (per dot, indexed like graph.nodes) and momentum
    struct Dot { var ux = 0.0, uy = 0.0, vx = 0.0, vy = 0.0, f = 0.0, d = 0.0, op = 1.0 }
    var dots: [Dot] = []
    struct Born { var t: TimeInterval; var full: Bool; var kicked = false }
    /// Who is plopping in and when their turn starts (seconds on the draw clock); entries drop out when it is over.
    private(set) var born: [String: Born] = [:]
    private var floating = false, gliding = false, fading = false
    private(set) var selFade = 0.0, labelOp = 0.0   // eased 0...1: selection dim on links, group-name visibility
    private(set) var limitHits = 0                  // pinch pushed past a zoom limit (once per overshoot)
    private var overLimit = false
    private var glideV = (x: 0.0, y: 0.0)
    private var panV = (x: 0.0, y: 0.0, t: 0.0)
    private var prevView = (x: 0.0, y: 0.0, k: 1.0), prevT = 0.0
    var reduceMotion = UIAccessibility.isReduceMotionEnabled
    // group by, background orbs and the group name labels
    private(set) var groupBy = GroupBy.none
    private var keys: [String: GroupKeys] = [:]
    var focus: String?                          // the isolated group
    private(set) var orbCur: [OrbState] = [], orbFrom: [OrbState] = []
    private(set) var groupFor: [String?] = []   // which group each orb wraps
    private(set) var ovals: [String: MindmapMath.Oval] = [:]
    private var blendStart: TimeInterval?, blendDur = 0.0
    private(set) var blending = false
    private var lastSize = CGSize(width: 393, height: 852)

    // FPS meter (-mindmapFPS YES)
    private let meter = UserDefaults.standard.bool(forKey: "mindmapFPS")
    private var last: TimeInterval = 0, second: TimeInterval = 0, frames = 0, worst = 0.0, drawMs = 0.0

    /// Rebuild only when the set of people changes; old positions are kept.
    func sync(ids: [String], pairs: [(String, String)], scores: [(id: String, score: Int)], initials: [String: String] = [:], groupKeys: [String: GroupKeys] = [:], weak: Set<String> = []) {
        self.initials = initials; self.weak = weak
        let keysChanged = keys.mapValues { [$0.city, $0.met, $0.job] } != groupKeys.mapValues { [$0.city, $0.met, $0.job] }
        keys = groupKeys
        let sig = ids.joined(separator: ",") + "|" + pairs.map { "\($0.0)-\($0.1)" }.joined(separator: ",")
        radii = MindmapMath.radii(scores)
        guard sig != signature else {
            if keysChanged { regroup() } // an edit moved someone to another group; positions stay
            return
        }
        signature = sig
        var prev: [String: (x: Double, y: Double)] = [:]
        for n in graph.nodes { prev[n.id] = (n.x, n.y) }
        graph = ForceGraph(ids: ids, pairs: pairs, prev: prev)
        fitted = false
        selected = nil; depth = [:]; focus = nil
        regroup()
        dots = graph.nodes.map { let r = radii[$0.id] ?? 12; return Dot(f: MindmapMath.floatOf($0.id, r: r), d: MindmapMath.depthOf($0.id, r: r)) }
    }

    var settled: Bool { graph.alpha <= 0.01 && fitted && anim == nil && !gliding && !floating && !blending && !fading && born.isEmpty }

    /// Queue plops 0.35 s apart; from the fourth on a person only fades in.
    func plop(_ ids: [String], now: TimeInterval) {
        for (i, id) in ids.enumerated() { born[id] = Born(t: now + Double(min(i, Plop.cap - 1)) * Plop.gap, full: i < Plop.cap) }
    }

    /// When a turn starts the neighbours are pushed outward through the float spring (layout positions do not move).
    private func stepPlops(now: TimeInterval) {
        for (id, b) in born {
            if now - b.t > 1.5 { born[id] = nil; continue }
            guard !b.kicked, now >= b.t else { continue }
            born[id]?.kicked = true
            guard b.full, !reduceMotion, let n = graph.index[id] else { continue }
            let c = graph.nodes[n], discR = MindmapMath.disc(radii[id] ?? 8)
            for j in graph.nodes.indices where j != n && j < dots.count {
                let dx = graph.nodes[j].x - c.x, dy = graph.nodes[j].y - c.y, d = max(0.001, hypot(dx, dy))
                let peak = Plop.nudge(distance: d, discR: discR, reduce: false)
                guard peak > 0 else { continue }
                dots[j].vx += dx / d * peak * 14; dots[j].vy += dy / d * peak * 14   // the float spring swings out to about 1/14 of a kick's speed
            }
        }
    }

    func frame(now: TimeInterval, size: CGSize) {
        let dt = prevT > 0 ? min(0.05, now - prevT) : 0
        prevT = now
        if graph.alpha > 0.01 { graph.step() }
        let f = MindmapMath.fit(graph.nodes, width: size.width, height: size.height)
        fitK = f.k
        if !touched {
            x += (f.x - x) * 0.1; y += (f.y - y) * 0.1; k += (f.k - k) * 0.1
            if abs(f.x - x) + abs(f.y - y) + abs(f.k - k) * 100 < 0.5 { x = f.x; y = f.y; k = f.k; fitted = true } else { fitted = false }
        } else {
            fitted = true
            if let a = anim {
                x += (a.x - x) * a.rate; y += (a.y - y) * a.rate; k += (a.k - k) * a.rate
                if abs(a.k - k) <= 0.002 && abs(a.x - x) <= 0.5 && abs(a.y - y) <= 0.5 { anim = nil }
            }
        }
        if gliding { glide(dt, size) }
        stepPlops(now: now)
        stepFloat(dt)
        stepFade(dt)
        lastSize = size
        stepOrbs(now: now, size: size)
        guard meter else { return }
        if last > 0 { worst = max(worst, (now - last) * 1000) }
        last = now; frames += 1
        if second == 0 { second = now }
        if now - second >= 1 {
            print(String(format: "mindmap fps=%d worst=%.1f draw=%.2f", frames, worst, drawMs / Double(max(frames, 1))))
            second = now; frames = 0; worst = 0; drawMs = 0
        }
    }

    /// The Filters choice: regroup, auto-fit again, clear selection and focus, and blend the orbs to their groups.
    func setGroupBy(_ g: GroupBy) {
        groupBy = g
        touched = false; anim = nil; gliding = false
        select(nil); focus = nil
        regroup()
    }

    /// Group the people (singletons go to "Other"), hand each group the nearest free orb, and start the blend.
    private func regroup() {
        if groupBy == .none { graph.setGroups({ _ in "" }, last: nil) } else {
            let g = MindmapMath.groups(graph.nodes.map { ($0.id, groupBy.value(keys[$0.id] ?? GroupKeys())) })
            graph.setGroups({ g.groupOf[$0] ?? "" }, last: MindmapMath.other)
        }
        let w = lastSize.width, h = lastSize.height
        var order: [String] = [], sum: [String: (x: Double, y: Double, n: Double)] = [:]
        for n in graph.nodes where !n.group.isEmpty {
            if sum[n.group] == nil { order.append(n.group) }
            var c = sum[n.group] ?? (0, 0, 0); c.x += n.x; c.y += n.y; c.n += 1; sum[n.group] = c
        }
        let had = !orbCur.isEmpty
        let count = max(Self.aura.count, order.count)
        while orbCur.count < count { orbCur.append(Self.orbHome(orbCur.count, w, h)) }
        var free = Array(0..<count)
        groupFor = [String?](repeating: nil, count: max(count, orbCur.count))
        for (_, g) in order.enumerated().sorted(by: { (sum[$0.element]!.n, -Double($0.offset)) > (sum[$1.element]!.n, -Double($1.offset)) }) {
            let c = sum[g]!, gx = w / 2 + x + c.x / c.n * k, gy = h / 2 + y + c.y / c.n * k
            let d = { (i: Int) -> Double in let o = Self.orbHome(i, w, h); return hypot(o.x - gx, o.y - gy) }
            let best = free.indices.min { d(free[$0]) < d(free[$1]) }!
            groupFor[free.remove(at: best)] = g
        }
        orbFrom = orbCur
        blendStart = nil
        blendDur = had && !reduceMotion ? Self.blendSeconds : 0
        blending = blendDur > 0
    }

    private func stepOrbs(now: TimeInterval, size: CGSize) {
        let w = size.width, h = size.height
        // ungrouped: keep the old names until they have faded out
        if groupBy != .none { ovals = MindmapMath.groupOvals(graph.nodes, radii: radii) } else if labelOp <= 0 { ovals = [:] }
        if blendDur > 0 && blendStart == nil { blendStart = now }
        let t = blendDur > 0 ? min(1, (now - (blendStart ?? now)) / blendDur) : 1
        blending = t < 1
        for i in orbCur.indices {
            let home = Self.orbHome(i, w, h)
            var target = groupBy == .none ? home : OrbState(x: home.x, y: home.y, w: home.w * 0.6, h: home.h * 0.6, blur: home.blur, op: 0)
            if let g = groupFor[i], let b = ovals[g] {
                target = OrbState(x: w / 2 + x + b.cx * k, y: h / 2 + y + b.cy * k, w: b.w * k, h: b.h * k,
                                  blur: Self.groupBlur, op: focus != nil && focus != g ? 0.3 : 1)
            }
            orbCur[i] = t < 1 && i < orbFrom.count ? Self.mix(orbFrom[i], target, Self.ease(t)) : target
        }
    }

    /// Ease each dot's opacity (selection / isolated group dim, ~0.25 s), the link dim and the group names; instant under Reduce Motion.
    private func stepFade(_ dt: Double) {
        let a = reduceMotion ? 1 : 1 - exp(-dt / 0.08)
        var busy = false
        for i in dots.indices {
            let n = graph.nodes[i], d = depth[n.id]
            let t = focus != nil && n.group != focus ? 0.08 : selected == nil ? 1 : d == 0 ? 1 : d == 1 ? 0.55 : 0.08
            dots[i].op += (t - dots[i].op) * a
            if abs(t - dots[i].op) < 0.005 { dots[i].op = t } else { busy = true }
        }
        let ts = selected == nil ? 0.0 : 1.0
        selFade += (ts - selFade) * a
        if abs(ts - selFade) < 0.005 { selFade = ts } else { busy = true }
        let tl = groupBy == .none ? 0.0 : 1.0
        labelOp = reduceMotion ? tl : labelOp + max(-1, min(1, tl - labelOp)) * min(1, dt / 0.25)
        if abs(tl - labelOp) < 0.01 { labelOp = tl } else { busy = true }
        fading = busy
    }

    /// A group's name is drawn at its oval's center; this is the same box for drawing and hit testing.
    func labelRect(_ g: String, size: CGSize) -> CGRect? {
        guard let o = ovals[g] else { return nil }
        let w = Double(g.count) * 7.4 + 20, h = 28.0
        return CGRect(x: size.width / 2 + x + o.cx * k - w / 2, y: size.height / 2 + y + o.cy * k - h / 2, width: w, height: h)
    }

    func labelHit(_ p: CGPoint, size: CGSize) -> String? {
        ovals.keys.sorted().first { labelRect($0, size: size)?.contains(p) == true }
    }

    func toggleFocus(_ g: String) { focus = focus == g ? nil : g; select(nil) }

    /// Leave each dot behind by its share of how far the view carried it this frame, then let its spring pull it back.
    private func stepFloat(_ dt: Double) {
        let carried = touched && !reduceMotion
        var restless = false
        for i in dots.indices {
            if carried {
                dots[i].ux -= (x - prevView.x + graph.nodes[i].x * (k - prevView.k)) * dots[i].f
                dots[i].uy -= (y - prevView.y + graph.nodes[i].y * (k - prevView.k)) * dots[i].f
            }
            var s = dots[i]
            s.vx += (-MindmapMath.floatK * s.ux - MindmapMath.floatC * s.vx) * dt
            s.vy += (-MindmapMath.floatK * s.uy - MindmapMath.floatC * s.vy) * dt
            s.ux += s.vx * dt; s.uy += s.vy * dt
            let u = hypot(s.ux, s.uy), cap = MindmapMath.floatMax * 3
            if u > cap { s.ux *= cap / u; s.uy *= cap / u }
            if u > 0.05 || abs(s.vx) + abs(s.vy) > 0.5 { restless = true } else { s.ux = 0; s.uy = 0; s.vx = 0; s.vy = 0 }
            dots[i] = s
        }
        floating = restless
        prevView = (x, y, k)
    }

    /// Where a dot is drawn on screen: its spot pushed out from the screen center by its depth, plus its float eased into floatMax.
    func drawnPosition(_ i: Int, size: CGSize) -> CGPoint {
        let n = graph.nodes[i], s = dots[i]
        let p = reduceMotion ? 0 : s.d * MindmapMath.parallax
        let u = reduceMotion ? 0 : hypot(s.ux, s.uy)
        let soft = u > 0.01 ? MindmapMath.floatMax * tanh(u / MindmapMath.floatMax) / u : 1
        return CGPoint(x: size.width / 2 + (x + n.x * k) * (1 + p) + s.ux * soft,
                       y: size.height / 2 + (y + n.y * k) * (1 + p) + s.uy * soft)
    }

    /// How far the view may go: the people must still cover at least a quarter of the screen each way.
    private func panRange(_ size: CGSize) -> (x0: Double, x1: Double, y0: Double, y1: Double)? {
        guard let x0 = graph.nodes.map(\.x).min(), let x1 = graph.nodes.map(\.x).max(),
              let y0 = graph.nodes.map(\.y).min(), let y1 = graph.nodes.map(\.y).max() else { return nil }
        let w = size.width / 4, h = size.height / 4
        return (-w - x1 * k, w - x0 * k, -h - y1 * k, h - y0 * k)
    }

    /// Keep a released pan moving, slowing like an iOS scroll; past the edge of the people it brakes, then springs back.
    func startGlide(vx: Double, vy: Double) {
        let speed = hypot(vx, vy)
        guard speed >= 120, !reduceMotion else { return }
        let cap = min(1, 3000 / speed)
        glideV = (vx * cap, vy * cap); gliding = true; anim = nil
    }

    private func glide(_ dt: Double, _ size: CGSize) {
        let decay = exp(-dt / MindmapMath.glideTau)
        x += glideV.x * MindmapMath.glideTau * (1 - decay)
        y += glideV.y * MindmapMath.glideTau * (1 - decay)
        glideV.x *= decay; glideV.y *= decay
        let r = panRange(size), brake = exp(-dt / 0.06)
        if let r, x < r.x0 || x > r.x1 { glideV.x *= brake }
        if let r, y < r.y0 || y > r.y1 { glideV.y *= brake }
        guard hypot(glideV.x, glideV.y) <= 10 else { return }
        gliding = false
        if let r, x < r.x0 || x > r.x1 || y < r.y0 || y > r.y1 {
            animateTo((min(r.x1, max(r.x0, x)), min(r.y1, max(r.y0, y)), k), rate: 0.12)
        }
    }

    func addDraw(ms: Double) { if meter { drawMs += ms } }

    // MARK: view control (ports of MindmapScreen.tsx)

    func select(_ id: String?) {
        selected = id
        depth = [:]
        guard let id, let i = graph.index[id] else { return }
        depth[id] = 0
        for l in graph.links {
            if l.a == i { depth[graph.nodes[l.b].id] = depth[graph.nodes[l.b].id] ?? 1 }
            if l.b == i { depth[graph.nodes[l.a].id] = depth[graph.nodes[l.a].id] ?? 1 }
        }
    }

    func animateTo(_ t: (x: Double, y: Double, k: Double), rate: Double = 0.16) {
        touched = true
        anim = (t.x, t.y, t.k, rate)
    }

    /// Zoom to a person and center them with their direct connections in view.
    func flyTo(_ id: String, size: CGSize) {
        guard let i = graph.index[id] else { return }
        var near: Set<Int> = [i]
        for l in graph.links { if l.a == i { near.insert(l.b) }; if l.b == i { near.insert(l.a) } }
        let ns = near.map { graph.nodes[$0] }
        let x0 = ns.map(\.x).min()!, x1 = ns.map(\.x).max()!, y0 = ns.map(\.y).min()!, y1 = ns.map(\.y).max()!
        let k = min(1.4, max(0.35, min((size.width - 110) / (x1 - x0 + 90), (size.height - 360) / (y1 - y0 + 90))))
        animateTo((-(x0 + x1) / 2 * k, -(y0 + y1) / 2 * k + 20, k))   // +20: room for the name pill below
    }

    /// Past a limit only a third of the gesture counts, and the stretch is capped.
    func zoom(at p: CGPoint, factor: Double, size: CGSize) {
        var f = factor
        let lo = MindmapMath.minK(fitK: fitK), hi = MindmapMath.maxK
        let over = (k <= lo && f < 1) || (k >= hi && f > 1)
        if over { f = pow(f, 0.3); if !overLimit { limitHits += 1 } }
        overLimit = over
        let nk = min(hi * 1.25, max(lo * 0.7, k * f))
        let px = p.x - size.width / 2, py = p.y - size.height / 2
        x = px - (px - x) / k * nk
        y = py - (py - y) / k * nk
        k = nk
        touched = true; anim = nil; gliding = false
    }

    /// Let go of a pinch: spring back if it went too far.
    func settle(_ size: CGSize) {
        let lo = MindmapMath.minK(fitK: fitK), hi = MindmapMath.maxK
        if k < lo {
            let f = MindmapMath.fit(graph.nodes, width: size.width, height: size.height)
            animateTo((f.x, f.y, f.k), rate: 0.12)
        } else if k > hi {
            animateTo((x * hi / k, y * hi / k, hi), rate: 0.12)
        }
    }

    func pan(_ dx: Double, _ dy: Double) { x += dx; y += dy; touched = true; anim = nil; gliding = false }

    /// Topmost node whose disc contains p; faded nodes can't be hit while someone is selected.
    func hit(_ p: CGPoint, size: CGSize) -> String? {
        for i in graph.nodes.indices.reversed() {
            let n = graph.nodes[i]
            if selected != nil && depth[n.id] == nil { continue }
            if let f = focus, n.group != f { continue }
            let c = drawnPosition(i, size: size), dr = MindmapMath.disc(radii[n.id] ?? 8) * k
            if hypot(p.x - c.x, p.y - c.y) <= dr { return n.id }
        }
        return nil
    }

    func moveNode(_ id: String, to p: CGPoint, size: CGSize) {
        guard let i = graph.index[id] else { return }
        graph.nodes[i].pinned = true
        graph.nodes[i].x = (p.x - size.width / 2 - x) / k
        graph.nodes[i].y = (p.y - size.height / 2 - y) / k
        graph.alpha = max(graph.alpha, 0.35)
    }

    /// Where a person is drawn on screen, and their disc radius, for the name pill.
    func place(_ id: String, size: CGSize) -> (p: CGPoint, r: Double)? {
        guard let i = graph.index[id] else { return nil }
        return (drawnPosition(i, size: size), MindmapMath.disc(radii[id] ?? 8) * k)
    }

    // MARK: touch (one finger: tap, pan or node drag; pinch is separate)

    func touchMoved(_ p: CGPoint, size: CGSize) {
        if !touching {
            touching = true; pinched = false; travel = 0; lastTouch = p; anim = nil; gliding = false
            panV = (0, 0, CACurrentMediaTime())
            if let id = hit(p, size: size), k >= MindmapMath.grabZoom, let i = graph.index[id] { grab = i; graph.nodes[i].pinned = true }
            return
        }
        guard !pinched else { lastTouch = p; return }
        travel += hypot(p.x - lastTouch.x, p.y - lastTouch.y)
        if let g = grab { moveNode(graph.nodes[g].id, to: p, size: size) } else if travel > 4 {
            let now = CACurrentMediaTime(), dt = now - panV.t
            if dt > 0.001 {
                let keep = dt > 0.1 ? 0 : 0.6   // smooth jittery samples, forget a pause
                panV = (panV.x * keep + (p.x - lastTouch.x) / dt * (1 - keep), panV.y * keep + (p.y - lastTouch.y) / dt * (1 - keep), now)
            }
            pan(p.x - lastTouch.x, p.y - lastTouch.y)
        }
        lastTouch = p
    }

    /// Returns the id to select (nil clears) when the touch was a tap, else .none.
    func touchEnded(_ p: CGPoint, size: CGSize) -> String?? {
        defer { touching = false; if let g = grab { graph.nodes[g].pinned = false }; grab = nil }
        if touching, !pinched, grab == nil, travel > 4, CACurrentMediaTime() - panV.t < 0.08 { startGlide(vx: panV.x, vy: panV.y) }
        guard touching, !pinched, travel <= 4 else { return .none }
        if let g = labelHit(p, size: size) { toggleFocus(g); return .some(nil) }
        let id = hit(p, size: size)
        focus = nil
        select(id)
        if let id { flyTo(id, size: size) }
        return .some(id)
    }

    /// How far the finger has moved since it went down (a long press only counts while this stays small).
    var touchTravel: Double { touching ? travel : .infinity }
    /// A long press took the touch: end it without the tap's select / fly-to.
    func cancelTouch() { touching = false; if let g = grab { graph.nodes[g].pinned = false }; grab = nil }

    func pinchBegan() { pinched = true; overLimit = false; if let g = grab { graph.nodes[g].pinned = false; grab = nil } }
}
