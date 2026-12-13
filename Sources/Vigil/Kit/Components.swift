import SwiftUI
import AppKit

// MARK: - Glass

/// Real behind-window blur, used under every Desktop Goods surface.
struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    init(_ material: NSVisualEffectView.Material = .hudWindow) { self.material = material }
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material; v.blendingMode = .behindWindow; v.state = .active
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) { v.material = material }
}

/// Dark glass panel: blur, a dark tint and a hairline edge.
struct GlassBackground: View {
    var radius: CGFloat
    init(radius: CGFloat = 22) { self.radius = radius }
    var body: some View {
        ZStack {
            VisualEffect(.hudWindow)
            PanelChrome(textureHeight: 90)
        }
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .overlay(SpecularEdge(radius: radius))
    }
}

extension View {
    /// Dark-mode, brand-font surface. Apply at the root of each window.
    func dgSurface() -> some View {
        self.modifier(SurfaceModifier())
    }
}

struct SurfaceModifier: ViewModifier {
    @ObservedObject var look = Appearance.shared
    func body(content: Content) -> some View {
        content.environment(\.colorScheme, .dark)
            .foregroundStyle(DG.ink)
            .font(DG.sans(13))
            .tint(look.accent)
            .id(look.revision)
    }
}

// MARK: - Small parts

struct Keycap: View {
    let keys: String
    init(_ keys: String) { self.keys = keys }
    var body: some View {
        Text(keys)
            .font(DG.mono(11, .medium))
            .foregroundStyle(DG.sub)
            .padding(.horizontal, 6).frame(minWidth: 22, minHeight: 20)
            .background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
            .overlay(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.black.opacity(0.35)).frame(height: 1).padding(.horizontal, 2)
            }
    }
}

struct Chip: View {
    enum Tone { case positive, neutral, accent }
    let text: String; let tone: Tone; let pulse: Bool
    init(_ text: String, tone: Tone = .neutral, pulse: Bool = false) { self.text = text; self.tone = tone; self.pulse = pulse }
    private var color: Color {
        switch tone {
        case .positive: return DG.positive
        case .neutral: return DG.mute
        case .accent: return DG.accentHi
        }
    }
    var body: some View {
        HStack(spacing: 6) {
            if pulse { PulseDot(color: color, size: 6) } else { Circle().fill(color).frame(width: 6, height: 6) }
            Text(text).font(DG.sans(11, .medium)).foregroundStyle(color)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(color.opacity(0.14), in: Capsule())
    }
}

/// A softly breathing dot. Driven by a clock (TimelineView) instead of a repeating animation,
/// so it can never drag the surrounding layout or window along with it.
struct PulseDot: View {
    let color: Color; let size: CGFloat; let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduce
    init(color: Color, size: CGFloat = 8, active: Bool = true) { self.color = color; self.size = size; self.active = active }
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !active || reduce)) { ctx in
            let t = (sin(ctx.date.timeIntervalSinceReferenceDate * .pi / 1.2) + 1) / 2   // 0...1, 2.4s loop
            Circle().fill(color).frame(width: size, height: size)
                .opacity(active && !reduce ? 0.45 + 0.55 * t : 1)
                .background(Circle().fill(color.opacity(active && !reduce ? 0.35 * t : 0)).frame(width: size * 2.2, height: size * 2.2))
        }
        .frame(width: size, height: size)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(DG.mono(10, .medium)).tracking(0.6).foregroundStyle(DG.mute)
            .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 2)
    }
}

struct HairlineDivider: View {
    init() {}
    var body: some View { Rectangle().fill(DG.hairline).frame(height: 1) }
}

// MARK: - Buttons

struct DGButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, ghost }
    let kind: Kind; let fill: Bool
    init(_ kind: Kind = .secondary, fill: Bool = false) { self.kind = kind; self.fill = fill }
    func makeBody(configuration: Configuration) -> some View { StyledButton(kind: kind, fill: fill, configuration: configuration) }

    struct StyledButton: View {
        let kind: Kind; let fill: Bool; let configuration: Configuration
        @State private var hover = false
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .font(DG.sans(13, .semibold))
                .foregroundStyle(kind == .primary ? Color(hex: 0x121212) : DG.ink)
                .padding(.horizontal, 14).frame(height: 34)
                .frame(maxWidth: fill ? .infinity : nil)
                .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(kind == .secondary ? DG.stroke : .clear, lineWidth: 1))
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .opacity(enabled ? 1 : 0.45)
                .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.12), value: hover)
                .onHover { hover = $0 }
        }
        var background: Color {
            switch kind {
            case .primary: return hover ? .white : DG.ink
            case .secondary: return Color.white.opacity(hover ? 0.12 : 0.07)
            case .ghost: return Color.white.opacity(hover ? 0.07 : 0)
            }
        }
    }
}

/// Small, quiet text-like button (footer links).
struct DGLinkStyle: ButtonStyle {
    init() {}
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(DG.sans(12, .medium)).foregroundStyle(DG.sub)
            .padding(.horizontal, 6).padding(.vertical, 4)
            .background(Color.white.opacity(configuration.isPressed ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
    }
}

// MARK: - Toggle

struct DGToggleStyle: ToggleStyle {
    init() {}
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 10) {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule().fill(configuration.isOn ? DG.accent : Color.white.opacity(0.14)).frame(width: 32, height: 18)
                Circle().fill(.white).frame(width: 14, height: 14).padding(2)
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
            }
            .animation(.spring(response: 0.25, dampingFraction: 0.75), value: configuration.isOn)
            .onTapGesture { configuration.isOn.toggle() }
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Trial meter

struct TrialMeter: View {
    let daysLeft: Int; let total: Int
    init(daysLeft: Int, total: Int = 7) { self.daysLeft = daysLeft; self.total = max(total, 1) }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Free trial").font(DG.sans(12)).foregroundStyle(DG.sub)
                Spacer()
                Text(daysLeft == 1 ? "1 day left" : "\(daysLeft) days left").font(DG.sans(12, .semibold))
            }
            HStack(spacing: 4) {
                ForEach(0..<total, id: \.self) { i in
                    Capsule().fill(i >= total - daysLeft ? DG.ink : Color.white.opacity(0.12)).frame(height: 4)
                }
            }
        }
    }
}

// MARK: - Highlighted search text

/// Tints every query word inside `text` with the accent.
struct HighlightedText: View {
    let text: String; let query: String; let size: CGFloat
    init(_ text: String, query: String, size: CGFloat = 13) { self.text = text; self.query = query; self.size = size }
    var body: some View { Text(attributed) }
    private var attributed: AttributedString {
        var a = AttributedString(text)
        a.swiftUI.font = DG.sans(size)
        for word in query.split(separator: " ") where !word.isEmpty {
            var search = a.startIndex..<a.endIndex
            while let r = a[search].range(of: String(word), options: [.caseInsensitive, .diacriticInsensitive]) {
                a[r].swiftUI.foregroundColor = DG.accentHi
                a[r].swiftUI.font = DG.sans(size, .semibold)
                search = r.upperBound..<a.endIndex
            }
        }
        return a
    }
}

// MARK: - App icon tile

/// Rounded square with the app's glyph, used in headers.
struct AppGlyphTile: View {
    let iconName: String; let size: CGFloat
    init(iconName: String = "AppIcon", size: CGFloat = 52) { self.iconName = iconName; self.size = size }
    var body: some View {
        AppIconImage(name: iconName).frame(width: size, height: size)
            .shadow(color: DG.accent.opacity(0.35), radius: size * 0.25, y: size * 0.12)
    }
}
