import SwiftUI

// Bottom bar: "Ask me about people" glass pill (-> Find) and a round add-person button (-> Add).
struct AskBar: View {
    /// Bevel's proportions: 62 pt controls, the same gap to the sides and the bottom of the screen, so the round ends
    /// sit concentric with the screen's corners. Narrower than the 16 pt cards behind. The host ignores the bottom safe area.
    static let height: CGFloat = 62, inset: CGFloat = 21
    @Environment(Nav.self) private var nav
    @Environment(\.accessibilityReduceMotion) private var reduce
    // Add / Find cover the bar; fading it in with the layer's timing means it is already arriving as the reveal shrinks away.
    private var covered: Bool { nav.layers.contains { if case .profile = $0 { false } else { true } } }
    private var slide: AnyTransition { reduce ? .opacity : .move(edge: .bottom).combined(with: .opacity) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let f = nav.focus {
                Button { nav.backToFocus() } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.left").font(Theme.font(12, .semibold))
                        Text(f.name).font(Theme.font(13, .medium))
                    }
                    .foregroundStyle(.white).padding(.leading, 10).padding(.trailing, 14).frame(height: 34).background(Theme.night, in: .capsule).hitArea(0, 5)
                }
                .buttonStyle(PressStyle(scale: 0.95))
                .accessibilityLabel("Back to \(f.name)")
                .transition(slide)
            }
            if let f = nav.showFilter {
                HStack(spacing: 8) {
                    Text("\(f.label) · \(f.ids.count)").font(Theme.font(14, .medium)).foregroundStyle(Theme.ink)
                    Button { nav.showFilter = nil } label: {
                        Image(systemName: "xmark").font(Theme.font(12, .semibold)).foregroundStyle(Theme.ink)
                            .frame(width: 36, height: 36).contentShape(.rect).hitArea(0, 4)
                    }
                    .buttonStyle(PressStyle(scale: 0.85))
                    .accessibilityLabel("Clear filter")
                }
                .padding(.leading, 16).padding(.trailing, 4).frame(height: 36) // trailing 4 + the 36 pt x keeps the glyph where it was
                .pastel(in: Capsule())
                .transition(slide)
            }
            bar
        }
        .padding([.horizontal, .bottom], Self.inset)
        .background(alignment: .bottom) {
            // fades over 170 pt, then 40 flat pt past the screen and 48 a side, so receding under a profile (RootView) never pulls its edge into view
            LinearGradient(colors: [Theme.shade.opacity(0), Theme.shade.opacity(0.45)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 170.0 / 231))
                .frame(height: 231).padding(.bottom, -40).padding(.horizontal, -48)
                .ignoresSafeArea(edges: .bottom).allowsHitTesting(false)
        }
        .opacity(covered ? 0 : 1).offset(y: covered && !reduce ? 24 : 0).allowsHitTesting(!covered)
        .animation(Motion.animation(Motion.layer, reduce: reduce), value: covered)
        .animation(Motion.animation(Motion.snap, reduce: reduce), value: nav.focus?.id)
        .animation(Motion.animation(Motion.snap, reduce: reduce), value: nav.showFilter)
    }

    private var bar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 0) {
                Button { nav.focus = nil; nav.revealOrigin = UnitPoint(x: 0.4, y: 0.95); nav.push(.find()) } label: {
                    Text("Ask me about people").font(Theme.font(16)).foregroundStyle(Theme.inkMuted)
                        .frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: Self.height).padding(.leading, 22).contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.98))
                Button { nav.focus = nil; nav.revealOrigin = UnitPoint(x: 0.4, y: 0.95); nav.push(.find(voice: true)) } label: {
                    Image(systemName: "mic").font(Theme.font(20)).foregroundStyle(Theme.ink).frame(width: 60, height: Self.height).contentShape(.rect)
                }
                .buttonStyle(PressStyle(scale: 0.9))
                .accessibilityLabel("Ask by voice")
            }
            .pastel(in: Capsule())
            Button { nav.revealOrigin = UnitPoint(x: 0.87, y: 0.94); nav.push(.add(mutualOf: nil)) } label: {
                Image(systemName: "person.badge.plus").font(Theme.font(20)).foregroundStyle(Theme.ink)
                    .frame(width: Self.height, height: Self.height)
                    .pastel(in: Circle())
            }
            .buttonStyle(PressStyle(scale: 0.92))
            .anchorPreference(key: CoachAnchorKey.self, value: .bounds) { $0 }
            .accessibilityLabel("Add person")
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// Where the add-person button is, so the first-run coach can point at it.
struct CoachAnchorKey: PreferenceKey {
    static var defaultValue: Anchor<CGRect>?
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}
