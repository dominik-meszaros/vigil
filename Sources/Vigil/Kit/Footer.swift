import SwiftUI
import AppKit
import ServiceManagement

/// Bottom of the menu: launch at login, a link to the signed build, quit.
struct VigilFooter: View {
    @State private var atLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Rectangle().fill(DG.hairline).frame(height: 1)
            Toggle(isOn: Binding(get: { atLogin }, set: { on in
                do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch {}
                atLogin = SMAppService.mainApp.status == .enabled
            })) { Text("Launch at login").font(DG.sans(12)).foregroundStyle(DG.sub) }
                .toggleStyle(DGToggleStyle())
            HStack(spacing: 2) {
                Button("Source") { NSWorkspace.shared.open(URL(string: "https://github.com/dominik-meszaros/vigil")!) }.buttonStyle(DGLinkStyle())
                Button("More Mac apps") { NSWorkspace.shared.open(URL(string: "https://desktopgoods.app/?ref=vigil-oss")!) }.buttonStyle(DGLinkStyle())
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.buttonStyle(DGLinkStyle()).keyboardShortcut("q")
            }
            .padding(.horizontal, -6)
        }
    }
}
