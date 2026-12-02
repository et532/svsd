import SwiftUI
import UIKit

extension Color {
    init(hex: String) {
        let s = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let v = UInt64(s, radix: 16) ?? 0
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
}

extension Color {
    /// A color that follows light / dark mode (and the in-app Appearance setting, which sets the color scheme).
    init(light: String, dark: String) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(Color(hex: dark)) : UIColor(Color(hex: light)) })
    }
}

// Tokens from DESIGN-FOUNDATION.md / the web app's :root. The app uses off-white, never the old cream.
// Palette (2026-11-27, user's call): neutrals tinted toward the ink's lavender, `night` for primary buttons,
// one blue `accent` for active / recording / open states, and `lime` only for the success toast.
enum Theme {
    static let bg = Color(light: "f4f3f6", dark: "100d14")
    static let ink = Color(light: "16121c", dark: "f1edf7")
    static let inkMuted = Color(light: "5b5361", dark: "a79fb0")
    static let night = Color(light: "1c1522", dark: "4a3d63") // buttons that carry white text
    static let pressed = Color(light: "16121c", dark: "ffffff").opacity(0.08)
    static let surface = Color(light: "faf7ff", dark: "1d1825") // pastel card / button fill
    static let edge = Color(light: "e6def5", dark: "322a40") // pastel hairline
    static let shade = Color(hex: "3b2a5e") // lavender-dark: bottom gradients, soft shadows
    static let lavender = Color(light: "eee7fb", dark: "262033") // text boxes (Composer)
    static let mapGround = Color(light: "edecf0", dark: "0b090e") // mindmap / Add / Find ground
    static let ground300 = Color(hex: "cdcbd1") // "Met ..." line on dark heroes
    static let lime = Color(hex: "d6f23c") // toast check and Undo
    static let accent = Color(light: "2F4FD0", dark: "7d93ff") // the one blue (the aura's): open moment, recording waveform
}

extension View {
    /// Plain card: the pastel fill with no edge and no shadow. Edged elements (ask bar, inputs, toggle, Settings button) use `pastel(in:)`.
    func glass(_ radius: CGFloat = 20) -> some View {
        background { RoundedRectangle(cornerRadius: radius).fill(Theme.surface.opacity(0.92)) }
    }

    /// Soft pastel surface (replaces Liquid Glass everywhere): a light lavender-white fill, a faint edge and a soft lavender shadow.
    func pastel<S: InsettableShape>(in shape: S, tint: Color = Theme.surface.opacity(0.92)) -> some View {
        background { shape.fill(tint) }
            .overlay { shape.strokeBorder(Theme.edge, lineWidth: 1) }
            .shadow(color: Color(hex: "9c88c9").opacity(0.18), radius: 10, y: 4)
    }

    /// Grows the tap area to `h` / `v` points on each side without moving anything, for controls drawn smaller than 44 pt.
    func hitArea(_ h: CGFloat = 0, _ v: CGFloat) -> some View {
        padding(.horizontal, h).padding(.vertical, v).contentShape(.rect).padding(.horizontal, -h).padding(.vertical, -v)
    }
}

extension Theme {
    /// Geist (bundled, Resources/Fonts). Falls back to the system font if a file is missing.
    static func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .light, .thin, .ultraLight: name = "Geist-Light"
        case .medium: name = "Geist-Medium"
        case .semibold, .bold, .heavy, .black: name = "Geist-SemiBold"
        default: name = "Geist-Regular"
        }
        return .custom(name, size: size, relativeTo: textStyle(size))
    }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(weight == .medium || weight == .semibold ? "GeistMono-Medium" : "GeistMono-Regular", size: size, relativeTo: textStyle(size))
    }
    /// Nearest text style by size, so Geist scales with Dynamic Type.
    private static func textStyle(_ size: CGFloat) -> Font.TextStyle {
        switch size {
        case ...12: .caption
        case ...13: .footnote
        case ...15: .subheadline
        case ...17: .body
        case ...20: .title3
        case ...24: .title2
        default: .title
        }
    }
}

/// The Appearance setting: follow the phone, or force light / dark.
enum Appearance: String, CaseIterable, Identifiable {
    static let key = "peepl.appearance"
    case system, light, dark
    var id: String { rawValue }
    var scheme: ColorScheme? { self == .system ? nil : self == .light ? .light : .dark }
}
