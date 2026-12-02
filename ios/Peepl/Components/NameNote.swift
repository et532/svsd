import SwiftUI

/// Wraps its children left to right, like text.
private struct Flow: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? 300, subviews).size
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let a = arrange(b.width, subviews)
        for (s, p) in zip(subviews, a.points) { s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: .unspecified) }
    }
    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var pts: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x > 0, x + sz.width > width { x = 0; y += row + 2; row = 0 }
            pts.append(CGPoint(x: x, y: y)); x += sz.width; row = max(row, sz.height); maxX = max(maxX, x)
        }
        return (pts, CGSize(width: maxX, height: y + row))
    }
}

/// The review note: every word of a detected name is outlined; tap one to retype it inline.
struct NameNote: View {
    @Binding var text: String
    @Binding var fixed: [(heard: String, meant: String)]
    let people: [any Named]
    let onPlain: () -> Void
    var interactive = true
    /// Typed notes: the caret offset (in characters) the user tapped; the name word under it opens for retyping at once.
    var startOffset: Int?
    /// Called after a retyped name is saved or abandoned (typed notes go back to the plain field).
    var onDone: (() -> Void)?

    /// `tail`: what is glued to a name ("," in "Voltcell,"); one view with it, so it can't wrap alone onto the next line.
    private struct Word: Identifiable { let id: Int; let text: String; let name: String?; let index: Int; var tail = ""; var start = 0 }
    @State private var editing: Int?
    @State private var typed = ""
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce

    private var words: [Word] {
        let names = NameFixes.outlines(text, people: people)
        var out: [Word] = [], base = 0 // base: where this segment starts in the text, in characters
        for (i, seg) in NameFixes.splitNames(text, names: names).enumerated() {
            var parts = seg.split(whereSeparator: \.isWhitespace).map(String.init)
            if i % 2 == 0, !out.isEmpty, let f = seg.first, !f.isWhitespace { out[out.count - 1].tail = parts.removeFirst() }
            var cursor = seg.startIndex
            for (j, w) in parts.enumerated() {
                let at = seg.range(of: w, range: cursor..<seg.endIndex)?.lowerBound ?? cursor
                out.append(Word(id: out.count, text: w, name: i % 2 == 1 ? seg : nil, index: j, start: base + seg.distance(from: seg.startIndex, to: at)))
                cursor = seg.index(at, offsetBy: w.count, limitedBy: seg.endIndex) ?? seg.endIndex
            }
            base += seg.count
        }
        return out
    }

    var body: some View {
        Flow {
            ForEach(words) { w in
                HStack(spacing: 0) {
                    if let name = w.name { nameWord(w, name) }
                    Text(w.name == nil ? w.text : w.tail).font(Theme.font(16)).foregroundStyle(Theme.ink).padding(.vertical, 1)
                        .contentShape(.rect).onTapGesture { if interactive { onPlain() } }
                }
                .padding(.trailing, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10).padding(.leading, 6)
        .animation(Motion.animation(Motion.snap, reduce: reduce), value: editing)
        .onAppear {
            if let o = startOffset, let w = words.first(where: { $0.name != nil && o >= $0.start && o < $0.start + $0.text.count }) { typed = ""; editing = w.id }
        }
    }

    @ViewBuilder private func nameWord(_ w: Word, _ name: String) -> some View {
        if editing == w.id {
            // What you type overwrites the old spelling from the left: "Jor" over "Jorden" reads Jor + faded "den".
            (Text(typed).foregroundStyle(.clear) + Text(String(w.text.dropFirst(typed.count))).foregroundStyle(Theme.ink.opacity(0.3)))
                .padding(.trailing, 2)
                .overlay(alignment: .leading) {
                    TextField("", text: $typed).focused($typing).foregroundStyle(Theme.ink)
                        .autocorrectionDisabled().textInputAutocapitalization(.words)
                        .onSubmit { save(w, name) }
                }
            .font(Theme.font(16)).padding(.horizontal, 3).padding(.vertical, 1)
            .overlay { Outline(Theme.ink) }
            .onAppear { typing = true }
        } else if !interactive {
            Text(w.text).font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 3).padding(.vertical, 1)
                .overlay { Outline(Theme.ink.opacity(0.4)) }
        } else {
            Button { typed = ""; editing = w.id } label: {
                Text(w.text).font(Theme.font(16, .semibold)).foregroundStyle(Theme.ink).padding(.horizontal, 3).padding(.vertical, 1)
                    .overlay { Outline(Theme.ink.opacity(0.4)) }
            }
            .buttonStyle(PressStyle(scale: 0.95)).accessibilityLabel("Fix the name \(w.text)")
        }
    }

    private func save(_ w: Word, _ name: String) {
        let t = typed.trimmingCharacters(in: .whitespaces)
        editing = nil
        defer { onDone?() }
        guard !t.isEmpty, t != w.text else { return }
        text = NameFixes.rename(text, name: name, word: w.index, typed: t, people: people, fixed: &fixed)
    }
}

/// A name's outline, fading in over 0.2 s when it first appears.
private struct Outline: View {
    let color: Color
    init(_ c: Color) { color = c }
    @State private var shown = false
    var body: some View {
        RoundedRectangle(cornerRadius: 6).stroke(color, lineWidth: 1).opacity(shown ? 1 : 0)
            .onAppear { withAnimation(.easeOut(duration: 0.2)) { shown = true } }
    }
}

/// Marks a word as part of a name, for `NameOutlines`.
private struct OutlinedWord: TextAttribute {}

/// Draws the text, then a rounded outline around every marked word.
private struct OutlineRenderer: TextRenderer {
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        for line in layout {
            for run in line {
                ctx.draw(run)
                if run[OutlinedWord.self] != nil {
                    ctx.stroke(Path(roundedRect: run.typographicBounds.rect.insetBy(dx: -2.5, dy: 0), cornerRadius: 6),
                               with: .color(Theme.ink.opacity(0.4)), lineWidth: 1)
                }
            }
        }
    }
}

/// The note's text with names in bold and outlined, laid out like the text field it sits under (the field's own text is clear).
/// Both live in one scroll view, so the outlines move with the words.
struct NameOutlines: View {
    let text: String
    let people: [any Named]
    // A text field's lines are one font "leading" (1.6 pt for Geist 16) taller than Text's; without it the outlines drift down a line at a time.
    @ScaledMetric(relativeTo: .body) private var leading = 1.6

    /// Bold is wider than regular, which would wrap lines differently from the field; squeeze each bold word back to its regular width.
    private func kern(_ w: String) -> CGFloat {
        let size = UIFontMetrics(forTextStyle: .body).scaledValue(for: 16)
        guard let r = UIFont(name: "Geist-Regular", size: size), let b = UIFont(name: "Geist-SemiBold", size: size), !w.isEmpty else { return 0 }
        func width(_ f: UIFont) -> CGFloat { (w as NSString).size(withAttributes: [.font: f]).width }
        return (width(r) - width(b)) / CGFloat(w.count)
    }

    var body: some View {
        let segs = NameFixes.splitNames(text, names: NameFixes.outlines(text, people: people))
        let names = segs.enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
        segs.enumerated().reduce(Text("")) { all, seg in
            guard seg.offset % 2 == 1 else { return all + Text(seg.element) }
            // each word of a name is outlined on its own
            return seg.element.split(separator: " ", omittingEmptySubsequences: false).enumerated().reduce(all) {
                $0 + Text($1.offset > 0 ? " " : "")
                    + Text($1.element).font(Theme.font(16, .semibold)).kerning(kern(String($1.element))).customAttribute(OutlinedWord())
            }
        }
        .font(Theme.font(16)).lineSpacing(leading).padding(.bottom, leading).foregroundStyle(Theme.ink)
        .textRenderer(OutlineRenderer())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(names.isEmpty ? "" : "Names found: " + names.joined(separator: ", "))
        .accessibilityHidden(names.isEmpty)
    }
}
