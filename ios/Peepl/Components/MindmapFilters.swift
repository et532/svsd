import SwiftUI

/// Pastel pill under the view toggle on the mindmap; it opens a custom dropdown (not the system menu) that picks what the people are grouped by.
struct MindmapFilters: View {
    @Binding var selection: GroupBy
    @State private var open = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation(.snappy(duration: 0.25)) { open.toggle() } } label: {
                HStack(spacing: 8) {
                    Image(systemName: "slider.horizontal.3").font(Theme.font(16))
                    Text("Filters").font(Theme.font(15, .medium))
                    Image(systemName: "chevron.down").font(Theme.font(11, .medium)).rotationEffect(.degrees(open ? 180 : 0))
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                .pastel(in: Capsule())
            }
            .buttonStyle(PressStyle(scale: 0.96))
            .accessibilityLabel("Filters").accessibilityValue("Group by \(selection.rawValue)")
            if open {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Group by").font(Theme.font(12, .medium)).foregroundStyle(Theme.inkMuted).padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 4)
                    ForEach(GroupBy.allCases, id: \.self) { g in
                        Button {
                            selection = g
                            withAnimation(.snappy(duration: 0.25)) { open = false }
                        } label: {
                            HStack {
                                Text(g.rawValue).font(Theme.font(15)).foregroundStyle(Theme.ink)
                                Spacer(minLength: 24)
                                if g == selection { Image(systemName: "checkmark").font(Theme.font(13, .medium)).foregroundStyle(Theme.accent) }
                            }
                            .padding(.horizontal, 16).frame(minHeight: 44).contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle(scale: 0.98))
                        .accessibilityAddTraits(g == selection ? .isSelected : [])
                    }
                    Spacer().frame(height: 4)
                }
                .frame(width: 190, alignment: .leading)
                .pastel(in: RoundedRectangle(cornerRadius: 20))
                .transition(.scale(scale: 0.9, anchor: .topLeading).combined(with: .opacity))
            }
        }
    }
}
