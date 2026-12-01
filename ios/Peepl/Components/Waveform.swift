import SwiftUI

/// Scrolling input-level bars across the width it is given, newest at the right; `level` is polled every frame.
struct Waveform: View {
    let level: () -> Float
    @State private var history = [Float](repeating: 0, count: 128) // 765 pt of bars, wider than any iPhone

    init(level: @escaping () -> Float) { self.level = level }

    var body: some View {
        TimelineView(.animation) { ctx in
            Canvas { g, size in
                let bars = history.suffix(max(0, Int((size.width + 3) / 6))) // 3 pt bars, 3 pt apart
                for (i, v) in bars.reversed().enumerated() {
                    let h = 4 + CGFloat(v) * 28
                    let bar = CGRect(x: size.width - 3 - CGFloat(i) * 6, y: (size.height - h) / 2, width: 3, height: h)
                    g.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .color(Theme.accent))
                }
            }
            .frame(height: 36)
            .accessibilityHidden(true)
            .onChange(of: ctx.date) { _, _ in
                history.removeFirst()
                history.append(min(1, max(0, level())))
            }
        }
    }
}
