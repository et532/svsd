import SwiftUI

/// Add and Find grow out of the button that opened them, as a circle (web: clip-path circle from the tap point).
struct CircleReveal: Shape {
    var progress: Double
    var origin: UnitPoint
    var animatableData: Double { get { progress } set { progress = newValue } }
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.width * origin.x, y: r.height * origin.y)
        let far = max(hypot(c.x, c.y), hypot(r.width - c.x, c.y), hypot(c.x, r.height - c.y), hypot(r.width - c.x, r.height - c.y))
        let radius = 24 + (far * 1.25 - 24) * progress
        return Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: radius * 2, height: radius * 2))
    }
}

struct RevealTransition: Transition {
    var origin: UnitPoint
    func body(content: Content, phase: TransitionPhase) -> some View {
        content.clipShape(CircleReveal(progress: phase.isIdentity ? 1 : 0, origin: origin))
    }
}

/// A profile grows out of the row / card that opened it (like iOS's zoom transition): the page starts scaled down to the
/// row's width at the row's top-left, clipped to the row, and opens out to the whole screen. Frames are in the layers' space.
struct GrowTransition: Transition {
    var from: CGRect
    var to: CGRect
    func body(content: Content, phase: TransitionPhase) -> some View {
        let p = phase.isIdentity ? 1.0 : 0
        content
            // drawing only: if layout saw the move, the page lost its top safe area mid-flight, so its top was cut square and the buttons hit the edge
            .modifier(GrowEffect(from: from, to: to, progress: p).ignoredByLayout())
            .clipShape(GrowShape(from: from, to: to, progress: p))
            .opacity(p)
    }
}

private struct GrowEffect: GeometryEffect {
    var from: CGRect, to: CGRect, progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let s0 = to.width > 0 ? from.width / to.width : 1
        let s = s0 + (1 - s0) * progress
        let ox = from.minX + (to.minX - from.minX) * progress, oy = from.minY + (to.minY - from.minY) * progress
        return ProjectionTransform(CGAffineTransform(a: s, b: 0, c: 0, d: s, tx: ox - to.minX * s, ty: oy - to.minY * s))
    }
}

private struct GrowShape: Shape {
    var from: CGRect, to: CGRect, progress: Double
    var animatableData: Double { get { progress } set { progress = newValue } }
    func path(in r: CGRect) -> Path {
        func lerp(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }
        let rect = CGRect(x: lerp(from.minX, to.minX), y: lerp(from.minY, to.minY), width: lerp(from.width, to.width), height: lerp(from.height, to.height))
        // rounded like the banner's bottom all the way up; square only at rest, where 28 pt sits inside the screen's own corners
        return Path(roundedRect: rect, cornerRadius: progress < 1 ? lerp(min(20, from.height / 2), 28) : 0, style: .continuous)
    }
}

/// A button that opens someone's profile, growing it out of itself. The frame lives in a plain box, so scrolling doesn't redraw the row.
struct ProfileLink<Label: View>: View {
    let id: String
    var scale = 0.98
    @ViewBuilder let label: Label
    @Environment(Nav.self) private var nav
    @State private var box = FrameBox()
    var body: some View {
        Button { nav.open(id, from: box.frame) } label: { label }
            .buttonStyle(PressStyle(scale: scale))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { box.frame = $0 }
    }
}
final class FrameBox { var frame = CGRect.zero }
