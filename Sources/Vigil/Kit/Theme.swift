import SwiftUI
import AppKit

/// Desktop Goods design tokens. Matches the "App UI Kit" in Figma (Mac apps section).
enum DG {
    // MARK: Color
    /// The app's accent (customizable in the menu, see Appearance).
    static var accent: Color { Appearance.shared.accent }
    /// Accent for text and small marks on dark glass, lightened so it always reads.
    static var accentHi: Color { Appearance.shared.accentText }
    /// Text on a filled accent.
    static var onAccent: Color { Appearance.shared.onAccent }
    static let ink = Color(hex: 0xF4F4F2)
    // Secondary text is kept at 4.5:1 or better on the panel glass.
    static let sub = Color(hex: 0xBDBDB8)
    static let mute = Color(hex: 0xA2A29D)
    static let faint = Color(hex: 0x8C8C88)
    static let glass = Color(hex: 0x1C1C1E)
    static let positive = Color(hex: 0x2FB35A)
    static let danger = Color(hex: 0xFF5F57)
    static let hairline = Color.white.opacity(0.08)
    static let stroke = Color.white.opacity(0.12)
    static let well = Color.white.opacity(0.04)

    // MARK: Type (bundled in Contents/Resources/Fonts, falls back to system if missing)
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font.custom("Hanken Grotesk", size: size).weight(weight)
    }
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        Font.custom("Geist Mono", size: size).weight(weight)
    }

    // MARK: Motion. Fast in, soft out. Nothing over ~320ms.
    enum Motion {
        static let open = Animation.spring(response: 0.28, dampingFraction: 0.82)
        static let close = Animation.easeIn(duration: 0.14)
        static let row = Animation.spring(response: 0.32, dampingFraction: 0.86)
        static let select = Animation.spring(response: 0.22, dampingFraction: 0.9)
        static let filter = Animation.spring(response: 0.3, dampingFraction: 0.88)
        static let pin = Animation.spring(response: 0.34, dampingFraction: 0.7)
        static let toast = Animation.spring(response: 0.3, dampingFraction: 0.8)
        static let tick = Animation.spring(response: 0.18, dampingFraction: 0.6)
        static let fade = Animation.easeInOut(duration: 0.12)

        /// Reduce Motion turns every move into a short fade.
        static func pick(_ a: Animation, reduce: Bool) -> Animation { reduce ? fade : a }
    }

    static func haptic(_ p: NSHapticFeedbackManager.FeedbackPattern = .alignment) {
        NSHapticFeedbackManager.defaultPerformer.perform(p, performanceTime: .now)
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}
