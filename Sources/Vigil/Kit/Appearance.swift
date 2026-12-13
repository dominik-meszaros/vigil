import SwiftUI
import AppKit

/// Per-app look: accent colour, glass style and the signature texture.
/// Defaults come from the app's slug, the person can change accent and glass in the menu.
final class Appearance: ObservableObject {
    static let shared = Appearance()

    enum Glass: String, CaseIterable, Identifiable {
        case clear, tinted, solid
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    /// The texture each app carries at the top of its panels and windows.
    enum Pattern { case pleats, lines, halftone, sheets, bands, stars, dial, none }

    static let swatches: [UInt32] = [0xFF375F, 0x30D158, 0x0A84FF, 0xFF9F0A, 0x7D7AFF, 0xA6E22E]

    let slug: String
    let defaultAccent: UInt32
    let pattern: Pattern
    /// Apps with real wins (Stint) show the Celebrate switch.
    var hasCelebrations: Bool { slug == "stint" }

    @Published var accentHex: UInt32 { didSet { UserDefaults.standard.set(Int(accentHex), forKey: "dg.accent"); revision += 1 } }
    @Published var glass: Glass { didSet { UserDefaults.standard.set(glass.rawValue, forKey: "dg.glass") } }
    @Published var celebrate: Bool { didSet { UserDefaults.standard.set(celebrate, forKey: "dg.celebrate") } }
    /// Bumps when the accent changes so views that read DG.accent redraw.
    @Published private(set) var revision = 0

    init(bundle: Bundle = .main) {
        let slug = (bundle.infoDictionary?["DGSlug"] as? String ?? "app").lowercased()
        self.slug = slug
        switch slug {
        case "governor": defaultAccent = 0x30D158; pattern = .lines
        case "lift": defaultAccent = 0x0A84FF; pattern = .halftone
        case "stash": defaultAccent = 0xFF9F0A; pattern = .sheets
        case "curtain": defaultAccent = 0xFF453A; pattern = .pleats
        case "tuck": defaultAccent = 0xA6E22E; pattern = .bands
        case "vigil": defaultAccent = 0x7D7AFF; pattern = .stars
        case "stint": defaultAccent = 0xFF375F; pattern = .dial
        case "gauge": defaultAccent = 0x33D99E; pattern = .lines
        case "sweep": defaultAccent = 0xFDAD2E; pattern = .sheets
        case "frame": defaultAccent = 0xFF6178; pattern = .halftone
        case "fader": defaultAccent = 0x5E5CE6; pattern = .lines
        case "reel": defaultAccent = 0xFF5A4E; pattern = .halftone
        default: defaultAccent = 0xF2700F; pattern = .none
        }
        let d = UserDefaults.standard
        accentHex = (d.object(forKey: "dg.accent") as? Int).map { UInt32($0) } ?? defaultAccent
        glass = Glass(rawValue: d.string(forKey: "dg.glass") ?? "") ?? .clear
        celebrate = d.object(forKey: "dg.celebrate") as? Bool ?? true
    }

    var accent: Color { Color(hex: accentHex) }
    /// Lighter accent for text on dark glass, always readable.
    var accentText: Color {
        let c = NSColor(Color(hex: accentHex)).usingColorSpace(.sRGB) ?? .orange
        return Color(nsColor: c.blended(withFraction: 0.28, of: .white) ?? c)
    }
    /// Text colour that reads on a filled accent (dark on light accents like lime, white on deep ones).
    var onAccent: Color {
        let c = NSColor(Color(hex: accentHex)).usingColorSpace(.sRGB) ?? .orange
        let l = 0.2126 * c.redComponent + 0.7152 * c.greenComponent + 0.0722 * c.blueComponent
        return l > 0.55 ? Color(hex: 0x121212) : .white
    }
    var isDefaultAccent: Bool { accentHex == defaultAccent }
    var swatchesForApp: [UInt32] {
        Self.swatches.contains(defaultAccent) ? Self.swatches : [defaultAccent] + Self.swatches.dropLast()
    }
}

// MARK: - Grain

enum Grain {
    /// One small tile of white noise, drawn once and tiled.
    static let tile: NSImage = {
        let size = 128
        var bytes = [UInt8](repeating: 0, count: size * size * 4)
        var seed: UInt64 = 0x9E3779B97F4A7C15
        for i in 0..<(size * size) {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let v = UInt8(truncatingIfNeeded: seed >> 56)
            let a: UInt8 = v > 150 ? UInt8((Int(v) - 150) / 2) : 0
            bytes[i * 4] = 255; bytes[i * 4 + 1] = 255; bytes[i * 4 + 2] = 255; bytes[i * 4 + 3] = a
        }
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: size * 4, bitsPerPixel: 32)!
        bytes.withUnsafeBufferPointer { src in rep.bitmapData!.update(from: src.baseAddress!, count: src.count) }
        let img = NSImage(size: NSSize(width: size / 2, height: size / 2))
        img.addRepresentation(rep)
        return img
    }()
}

struct GrainOverlay: View {
    var opacity: Double
    init(opacity: Double = 0.5) { self.opacity = opacity }
    var body: some View {
        Image(nsImage: Grain.tile).resizable(resizingMode: .tile).opacity(opacity).allowsHitTesting(false)
    }
}

// MARK: - Signature texture

/// The app's own pattern, fading out from the top edge.
struct SignatureTexture: View {
    var pattern: Appearance.Pattern
    var color: Color
    init(pattern: Appearance.Pattern, color: Color) { self.pattern = pattern; self.color = color }

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            func fade(_ y: CGFloat) -> Double { max(0, 1 - Double(y / h)) }
            switch pattern {
            case .pleats:
                var x: CGFloat = 0
                while x < w {
                    let r = CGRect(x: x, y: 0, width: 14, height: h)
                    ctx.fill(Path(r), with: .linearGradient(Gradient(stops: [
                        .init(color: color.opacity(0), location: 0), .init(color: color.opacity(0.16), location: 0.5),
                        .init(color: color.opacity(0), location: 1)]), startPoint: CGPoint(x: x, y: 0), endPoint: CGPoint(x: x + 14, y: 0)))
                    x += 14
                }
            case .lines:
                var y: CGFloat = 0
                while y < h { ctx.fill(Path(CGRect(x: 0, y: y, width: w, height: 1)), with: .color(color.opacity(0.22 * fade(y)))); y += 4 }
            case .halftone:
                var y: CGFloat = 4
                while y < h {
                    var x: CGFloat = 4
                    let k = fade(y)
                    while x < w {
                        let d = 1 + 2.2 * k
                        ctx.fill(Path(ellipseIn: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d)), with: .color(color.opacity(0.35 * k)))
                        x += 8
                    }
                    y += 8
                }
            case .sheets:
                for i in 0..<6 {
                    var c = ctx
                    let r = CGRect(x: w - 180 + CGFloat(i) * 16, y: -30 + CGFloat(i) * 14, width: 200, height: 110)
                    c.translateBy(x: r.midX, y: r.midY); c.rotate(by: .degrees(-4 + Double(i) * 1.5)); c.translateBy(x: -r.midX, y: -r.midY)
                    c.stroke(Path(roundedRect: r, cornerRadius: 12), with: .color(color.opacity(0.12 + Double(i) * 0.05)), lineWidth: 1)
                }
            case .bands:
                for i in 0..<8 {
                    var c = ctx
                    c.rotate(by: .degrees(-6))
                    let y = CGFloat(i) * 14
                    c.fill(Path(roundedRect: CGRect(x: -40, y: y, width: w + 80, height: 7), cornerRadius: 4), with: .color(color.opacity(0.18 * fade(y))))
                }
            case .stars:
                var seed: UInt64 = 42
                func rnd() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1; return CGFloat(seed >> 40) / CGFloat(1 << 24) }
                for _ in 0..<70 {
                    let x = rnd() * w, y = rnd() * h, big = rnd() < 0.15
                    let d: CGFloat = big ? 2 : 1.2
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: d, height: d)), with: .color(.white.opacity((0.25 + Double(rnd()) * 0.5) * fade(y))))
                }
            case .dial:
                let c = CGPoint(x: w - 50, y: -10)
                var r: CGFloat = 20
                while r < 260 {
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(0.18 * max(0, 1 - Double(r / 260)))), lineWidth: 1)
                    r += 16
                }
                for i in 0..<60 {
                    let a = Double(i) / 60 * .pi * 2
                    let len: CGFloat = i % 5 == 0 ? 10 : 5
                    var p = Path()
                    p.move(to: CGPoint(x: c.x + cos(a) * 120, y: c.y + sin(a) * 120))
                    p.addLine(to: CGPoint(x: c.x + cos(a) * (120 + len), y: c.y + sin(a) * (120 + len)))
                    ctx.stroke(p, with: .color(color.opacity(0.35)), lineWidth: 1.2)
                }
            case .none: break
            }
        }
        .mask(LinearGradient(colors: [.white, .white.opacity(pattern == .pleats ? 0 : 0.6)], startPoint: .top, endPoint: .bottom))
        .allowsHitTesting(false)
    }
}

// MARK: - Panel chrome

/// Background for menu bar panels: tinted glass, the accent glow, the app texture and fine grain.
/// The system window behind it already blurs the desktop.
struct PanelChrome: View {
    @ObservedObject var look = Appearance.shared
    var textureHeight: CGFloat
    init(textureHeight: CGFloat = 110) { self.textureHeight = textureHeight }
    var body: some View {
        ZStack(alignment: .top) {
            Color(hex: 0x141416).opacity(look.glass == .solid ? 0.97 : 0.72)
            if look.glass == .tinted { look.accent.opacity(0.12) }
            LinearGradient(colors: [look.accent.opacity(0.16), look.accent.opacity(0)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45))
            SignatureTexture(pattern: look.pattern, color: look.accent).frame(height: textureHeight).frame(maxWidth: .infinity)
            GrainOverlay(opacity: 0.35)
        }
        .allowsHitTesting(false)
    }
}

/// Liquid edge: a bright top-left rim that fades, like light on a glass slab.
struct SpecularEdge: View {
    var radius: CGFloat
    init(radius: CGFloat) { self.radius = radius }
    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(LinearGradient(stops: [
                .init(color: .white.opacity(0.42), location: 0), .init(color: .white.opacity(0.07), location: 0.5),
                .init(color: .white.opacity(0.22), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

// MARK: - Settings row in every menu

struct AppearanceControls: View {
    @ObservedObject var look = Appearance.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    init() {}
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Accent").font(DG.sans(12)).foregroundStyle(DG.sub)
                Spacer()
                HStack(spacing: 7) {
                    ForEach(look.swatchesForApp, id: \.self) { hex in
                        Button { withAnimation(DG.Motion.pick(DG.Motion.select, reduce: reduce)) { look.accentHex = hex } } label: {
                            Circle().fill(Color(hex: hex)).frame(width: 15, height: 15)
                                .overlay(Circle().strokeBorder(.white, lineWidth: look.accentHex == hex ? 2 : 0).padding(-3.5))
                                .padding(3)
                        }
                        .buttonStyle(.plain)
                        .help(hex == look.defaultAccent ? "Default" : "")
                        .accessibilityLabel(hex == look.defaultAccent ? "Default accent" : "Accent colour")
                    }
                }
            }
            HStack {
                Text("Glass").font(DG.sans(12)).foregroundStyle(DG.sub)
                Spacer()
                HStack(spacing: 0) {
                    ForEach(Appearance.Glass.allCases) { g in
                        Button { withAnimation(DG.Motion.pick(DG.Motion.select, reduce: reduce)) { look.glass = g } } label: {
                            Text(g.label).font(DG.sans(11, .medium))
                                .foregroundStyle(look.glass == g ? DG.ink : DG.sub)
                                .padding(.horizontal, 10).frame(height: 22)
                                .background(look.glass == g ? Color.white.opacity(0.18) : .clear, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            if look.hasCelebrations {
                Toggle(isOn: $look.celebrate) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Celebrate wins").font(DG.sans(12)).foregroundStyle(DG.sub)
                        Text("Confetti when you hit your daily goal").font(DG.sans(11)).foregroundStyle(DG.mute)
                    }
                }
                .toggleStyle(DGToggleStyle())
            }
        }
    }
}

extension View {
    /// Root of a menu bar panel: brand surface plus the app's glass, glow and texture.
    func dgPanel() -> some View {
        self.dgSurface().background(PanelChrome())
    }
}
