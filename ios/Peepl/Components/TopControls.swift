import SwiftUI

enum Tab { case mindmap, connections }

// Glass pill that toggles Mindmap / Connections; the grey blob springs between the two buttons.
struct TopControls: View {
    @Binding var tab: Tab
    @Namespace private var blob
    @State private var bounce: [Tab: Int] = [:] // per icon, so only the newly selected one bounces
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        HStack(spacing: 2) {
            button(.mindmap, "circle.hexagongrid.fill", "Mindmap")
            button(.connections, "list.bullet", "Connections")
        }
        .padding(5)
        .frame(height: 54)
        .pastel(in: Capsule())
        // drag across the pill: the blob follows the finger to whichever half it is over (taps on the buttons still work)
        .highPriorityGesture(DragGesture(minimumDistance: 8).onChanged { v in
            let t: Tab = v.location.x < 54 ? .mindmap : .connections   // pill is about 108 pt wide: 5 + 44 + 2 + 44 + 5
            if tab != t { bounce[t, default: 0] += 1; withAnimation(Motion.animation(Motion.pop, reduce: reduce)) { tab = t } }
        })
        .sensoryFeedback(.selection, trigger: tab)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }

    private func button(_ t: Tab, _ symbol: String, _ label: String) -> some View {
        Button {
            if tab != t { bounce[t, default: 0] += 1 }
            withAnimation(Motion.animation(Motion.pop, reduce: reduce)) { tab = t }
        } label: {
            Image(systemName: symbol)
                .font(Theme.font(18))
                .foregroundStyle(Theme.ink)
                .symbolEffect(.bounce, value: bounce[t, default: 0])
                .frame(width: 44, height: 44)
                .background {
                    if tab == t { Circle().fill(Theme.pressed).matchedGeometryEffect(id: "blob", in: blob) }
                }
        }
        .buttonStyle(PressStyle(scale: 0.92))
        .accessibilityLabel(label)
        .accessibilityAddTraits(tab == t ? .isSelected : [])
    }
}
