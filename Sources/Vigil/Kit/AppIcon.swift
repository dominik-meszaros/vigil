import SwiftUI
import AppKit

/// Loads <name>.png (or the app icon) from the bundle.
struct AppIconImage: View {
    let name: String
    init(name: String) { self.name = name }
    var body: some View {
        Image(nsImage: NSImage(named: name) ?? NSApp.applicationIconImage).resizable().interpolation(.high)
    }
}
