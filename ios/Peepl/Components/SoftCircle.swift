import SwiftUI

/// A circle softened like `.blur(radius: sigma)` but drawn as one radial gradient (the gaussian edge, as the mindmap orbs do),
/// so scrolling or resizing the page it sits on doesn't re-run a blur filter. `diameter` is the circle before softening.
struct SoftCircle: View {
    let color: Color, diameter: CGFloat, sigma: CGFloat
    var body: some View {
        let r = diameter / 2, ext = r + 2.5 * sigma
        let stops = (0...16).map { j -> Gradient.Stop in
            let u = Double(j) / 16, d = u * Double(ext)
            return .init(color: color.opacity(j == 16 ? 0 : 0.5 * erfc((d - Double(r)) / (Double(sigma) * 2.0.squareRoot()))), location: u)
        }
        Circle().fill(RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: ext)).frame(width: ext * 2, height: ext * 2)
    }
}
