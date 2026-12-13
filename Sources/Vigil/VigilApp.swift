import SwiftUI
import AppKit
import IOKit.pwr_mgt

/// Vigil keeps the Mac awake for a while, then lets it sleep normally again.
/// It holds a standard IOKit power assertion (the same mechanism `caffeinate` uses), so nothing is changed
/// in System Settings and the assertion disappears the moment Vigil stops or quits.
@main
struct VigilApp: App {
    @StateObject private var vigil = VigilModel()
    var body: some Scene {
        MenuBarExtra {
            VigilMenu(vigil: vigil)
        } label: {
            VigilLabel(vigil: vigil)
        }
        .menuBarExtraStyle(.window)
    }
}

enum VigilTheme {
    static var accent: Color { DG.accent }
    static var ink: Color { DG.onAccent }
}

struct VigilSettings: Codable, Equatable {
    var keepDisplayOn = true
    var lastMinutes = 60
}

@MainActor
final class VigilModel: ObservableObject {
    /// nil = not awake. Date.distantFuture = no time limit.
    @Published private(set) var until: Date?
    @Published private(set) var startedAt: Date?
    @Published private(set) var watchedApp: NSRunningApplication?
    @Published var now = Date()
    @Published var settings: VigilSettings {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: "settings")
            if settings.keepDisplayOn != oldValue.keepDisplayOn, isAwake { reassert() }
        }
    }

    private var assertion: IOPMAssertionID = 0
    private var ticker: Timer?
    private var hotKey: HotKey?
    private var quitObserver: Any?

    var isAwake: Bool { until != nil }
    var unlimited: Bool { until == .distantFuture && watchedApp == nil }
    var remaining: TimeInterval { guard let until, until != .distantFuture else { return 0 } ; return max(0, until.timeIntervalSince(now)) }
    var progress: Double {
        guard let until, let startedAt, until != .distantFuture else { return 1 }
        let total = until.timeIntervalSince(startedAt)
        return total > 0 ? max(0, min(1, remaining / total)) : 0
    }

    init() {
        settings = (UserDefaults.standard.data(forKey: "settings")).flatMap { try? JSONDecoder().decode(VigilSettings.self, from: $0) } ?? VigilSettings()
        hotKey = HotKey(.init(keyCode: 0x00 /* A */, modifiers: [.option, .command])) { [weak self] in
            Task { @MainActor in self?.toggle() }
        }
        quitObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in
                guard let self, let watched = self.watchedApp, app?.processIdentifier == watched.processIdentifier else { return }
                self.stop()
            }
        }
    }

    func toggle() { isAwake ? stop() : start(minutes: settings.lastMinutes) }

    /// minutes == 0 means no time limit.
    func start(minutes: Int) {
        watchedApp = nil
        settings.lastMinutes = minutes
        begin(until: minutes == 0 ? .distantFuture : Date().addingTimeInterval(TimeInterval(minutes * 60)))
    }

    /// Adds time to a running session, or starts one.
    func extend(minutes: Int) {
        guard isAwake, let current = until, current != .distantFuture else { start(minutes: minutes); return }
        until = current.addingTimeInterval(TimeInterval(minutes * 60))
        DG.haptic(.levelChange)
    }

    func stayAwakeWhile(_ app: NSRunningApplication) {
        watchedApp = app
        begin(until: .distantFuture)
    }

    private func begin(until date: Date) {
        startedAt = Date(); now = Date(); until = date
        reassert()
        ticker?.invalidate()
        ticker = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        DG.haptic(.levelChange)
    }

    private func tick() {
        now = Date()
        if let until, until != .distantFuture, now >= until { stop() }
    }

    func stop() {
        release()
        ticker?.invalidate(); ticker = nil
        until = nil; startedAt = nil; watchedApp = nil
    }

    private func reassert() {
        release()
        let type = (settings.keepDisplayOn ? kIOPMAssertionTypePreventUserIdleDisplaySleep : kIOPMAssertionTypePreventUserIdleSystemSleep) as CFString
        let reason = "Vigil is keeping your Mac awake" as CFString
        IOPMAssertionCreateWithName(type, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason, &assertion)
    }

    private func release() {
        if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    }

    /// Regular apps the user can pick for "until an app quits".
    var pickableApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier != Bundle.main.bundleIdentifier }
            .sorted { ($0.localizedName ?? "") < ($1.localizedName ?? "") }
    }

    static func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded(.up)); let h = s / 3600, m = (s % 3600) / 60, sec = s % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, sec) : String(format: "%d:%02d", m, sec)
    }
    static func short(_ t: TimeInterval) -> String {
        let m = Int((t / 60).rounded(.up)); return m >= 60 ? String(format: "%d:%02d", m / 60, m % 60) : "\(m)m"
    }
}

// MARK: - Menu bar label

struct VigilLabel: View {
    @ObservedObject var vigil: VigilModel
    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: VigilGlyph.image(open: vigil.isAwake))
            if vigil.isAwake {
                Text(vigil.watchedApp != nil ? "app" : vigil.unlimited ? "∞" : VigilModel.short(vigil.remaining))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .monospacedDigit()
            }
        }
    }
}

enum VigilGlyph {
    static func image(open: Bool) -> NSImage {
        let img = NSImage(size: NSSize(width: 18, height: 14), flipped: true) { _ in
            NSColor.black.setStroke(); NSColor.black.setFill()
            if open {
                let eye = NSBezierPath()
                eye.lineWidth = 1.6
                eye.move(to: NSPoint(x: 1.5, y: 7))
                eye.curve(to: NSPoint(x: 16.5, y: 7), controlPoint1: NSPoint(x: 5, y: 0.5), controlPoint2: NSPoint(x: 13, y: 0.5))
                eye.curve(to: NSPoint(x: 1.5, y: 7), controlPoint1: NSPoint(x: 13, y: 13.5), controlPoint2: NSPoint(x: 5, y: 13.5))
                eye.stroke()
                NSBezierPath(ovalIn: NSRect(x: 6.5, y: 4, width: 5, height: 6)).fill()
            } else {
                let lid = NSBezierPath()
                lid.lineWidth = 1.6; lid.lineCapStyle = .round
                lid.move(to: NSPoint(x: 1.5, y: 6))
                lid.curve(to: NSPoint(x: 16.5, y: 6), controlPoint1: NSPoint(x: 5, y: 11), controlPoint2: NSPoint(x: 13, y: 11))
                lid.stroke()
                for (x, dx) in [(5.0, -1.0), (9.0, 0.0), (13.0, 1.0)] {
                    let l = NSBezierPath(); l.lineWidth = 1.4; l.lineCapStyle = .round
                    l.move(to: NSPoint(x: x, y: 9.6)); l.line(to: NSPoint(x: x + dx, y: 12.4)); l.stroke()
                }
            }
            return true
        }
        img.isTemplate = true
        return img
    }
}

// MARK: - Menu

struct VigilMenu: View {
    @ObservedObject var vigil: VigilModel
    @State private var appPicker = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    private let presets: [(String, Int)] = [("15m", 15), ("1h", 60), ("3h", 180), ("∞", 0)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Group {
                if vigil.isAwake { countdown.transition(.opacity.combined(with: .scale(scale: 0.97))) }
                SectionLabel(vigil.isAwake ? "Extend" : "Keep awake for").padding(.horizontal, -8)
                presetRow
                if vigil.isAwake {
                    SectionLabel("While awake").padding(.horizontal, -8)
                    Toggle(isOn: $vigil.settings.keepDisplayOn) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Keep the display on").font(DG.sans(13))
                            Text("Screen stays lit, no screensaver").font(DG.sans(11)).foregroundStyle(DG.mute)
                        }
                    }
                    .toggleStyle(VigilToggleStyle())
                }
                untilApp
                HairlineDivider()
                Button {
                    withAnimation(DG.Motion.pick(DG.Motion.open, reduce: reduce)) { vigil.toggle() }
                } label: {
                    HStack {
                        Text(vigil.isAwake ? "Let it sleep" : "Keep awake").font(DG.sans(14, .semibold))
                        Spacer()
                        Keycap("⌥⌘A")
                    }
                }
                .buttonStyle(VigilButtonStyle(primary: !vigil.isAwake))
                .keyboardShortcut(.defaultAction)
            }
            VigilFooter()
        }
        .padding(16).frame(width: 330)
        .dgPanel()
        .animation(DG.Motion.pick(DG.Motion.open, reduce: reduce), value: vigil.isAwake)
    }

    private var header: some View {
        HStack(spacing: 10) {
            AppGlyphTile(size: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text("Vigil").font(DG.sans(14, .semibold))
                Text(vigil.isAwake ? "Your Mac won't sleep" : "Sleeping normally").font(DG.sans(11)).foregroundStyle(DG.mute)
                    .contentTransition(.opacity)
            }
            Spacer()
            if vigil.isAwake { VigilChip(text: "Awake") }
            else { Chip("Off") }
        }
    }

    private var countdown: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(vigil.watchedApp != nil ? "AWAKE UNTIL IT QUITS" : vigil.unlimited ? "AWAKE, NO TIME LIMIT" : "AWAKE FOR ANOTHER")
                .font(DG.mono(10, .semibold)).foregroundStyle(VigilTheme.accent)
            Group {
                if let app = vigil.watchedApp {
                    HStack(spacing: 10) {
                        if let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 40, height: 40) }
                        Text(app.localizedName ?? "App").font(DG.sans(30, .bold)).lineLimit(1)
                    }
                } else {
                    Text(vigil.unlimited ? "∞" : VigilModel.clock(vigil.remaining))
                        .font(DG.mono(52, .semibold)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .animation(reduce ? nil : DG.Motion.tick, value: Int(vigil.remaining))
                }
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.1))
                    Capsule().fill(VigilTheme.accent).frame(width: g.size.width * vigil.progress)
                        .animation(.linear(duration: 1), value: vigil.progress)
                }
            }
            .frame(height: 6)
            HStack {
                if let s = vigil.startedAt { Text("Started \(s.formatted(date: .omitted, time: .shortened))") }
                Spacer()
                if let u = vigil.until, u != .distantFuture { Text("Sleeps at \(u.formatted(date: .omitted, time: .shortened))") }
            }
            .font(DG.mono(11)).foregroundStyle(DG.mute)
        }
        .padding(16)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(VigilTheme.accent.opacity(0.35), lineWidth: 1))
    }

    private var presetRow: some View {
        HStack(spacing: 6) {
            ForEach(presets, id: \.1) { label, minutes in
                let selected = vigil.isAwake && vigil.watchedApp == nil && ((minutes == 0 && vigil.unlimited) || (minutes != 0 && vigil.settings.lastMinutes == minutes && !vigil.unlimited))
                Button {
                    withAnimation(DG.Motion.pick(DG.Motion.select, reduce: reduce)) {
                        if vigil.isAwake && minutes != 0 && !vigil.unlimited && vigil.watchedApp == nil { vigil.extend(minutes: minutes) }
                        else { vigil.start(minutes: minutes) }
                    }
                } label: {
                    Text(vigil.isAwake && minutes != 0 && !vigil.unlimited && vigil.watchedApp == nil ? "+\(label)" : label)
                        .font(DG.mono(13, selected ? .semibold : .regular))
                        .frame(maxWidth: .infinity).frame(height: 34)
                        .foregroundStyle(selected ? VigilTheme.ink : DG.ink)
                        .background(selected ? VigilTheme.accent : Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(selected ? .clear : DG.stroke, lineWidth: 1))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var untilApp: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { withAnimation(DG.Motion.open) { appPicker.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Until an app quits").font(DG.sans(13))
                        Text("Stays awake while it runs").font(DG.sans(11)).foregroundStyle(DG.mute)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        if let app = vigil.watchedApp, let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 14, height: 14) }
                        Text(vigil.watchedApp?.localizedName ?? "Pick").font(DG.sans(12, .medium))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(DG.mute)
                            .rotationEffect(.degrees(appPicker ? 180 : 0))
                    }
                    .padding(.horizontal, 8).frame(height: 26)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if appPicker {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(vigil.pickableApps, id: \.processIdentifier) { app in
                            Button {
                                vigil.stayAwakeWhile(app); withAnimation(DG.Motion.open) { appPicker = false }
                            } label: {
                                HStack(spacing: 8) {
                                    if let icon = app.icon { Image(nsImage: icon).resizable().frame(width: 18, height: 18) }
                                    Text(app.localizedName ?? "App").font(DG.sans(12)).foregroundStyle(DG.sub)
                                    Spacer()
                                }
                                .padding(.horizontal, 8).frame(height: 28).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 160)
                .padding(4).background(DG.well, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .transition(.opacity.combined(with: .offset(y: -4)))
            }
        }
    }
}

struct VigilChip: View {
    let text: String
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(VigilTheme.accent).frame(width: 6, height: 6)
                .opacity(on || reduce ? 1 : 0.35)
                .animation(reduce ? nil : .easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: on)
            Text(text).font(DG.sans(11, .medium))
        }
        .foregroundStyle(VigilTheme.accent)
        .padding(.horizontal, 8).frame(height: 20)
        .background(VigilTheme.accent.opacity(0.14), in: Capsule())
        .onAppear { on = true }
    }
}

struct VigilButtonStyle: ButtonStyle {
    let primary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14).frame(height: 40).frame(maxWidth: .infinity)
            .foregroundStyle(primary ? VigilTheme.ink : DG.ink)
            .background(primary ? VigilTheme.accent : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(primary ? .clear : DG.stroke, lineWidth: 1))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(DG.Motion.tick, value: configuration.isPressed)
    }
}

struct VigilToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule().fill(configuration.isOn ? VigilTheme.accent : Color.white.opacity(0.16)).frame(width: 34, height: 20)
                Circle().fill(configuration.isOn ? VigilTheme.ink : .white).frame(width: 16, height: 16).padding(2)
            }
            .animation(DG.Motion.select, value: configuration.isOn)
            .onTapGesture { configuration.isOn.toggle() }
        }
    }
}
