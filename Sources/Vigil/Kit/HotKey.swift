import AppKit
import Carbon.HIToolbox

/// System-wide keyboard shortcut via Carbon (still the only API that needs no Accessibility permission).
final class HotKey {
    struct Combo: Equatable {
        let keyCode: UInt32, modifiers: NSEvent.ModifierFlags
        init(keyCode: Int, modifiers: NSEvent.ModifierFlags) { self.keyCode = UInt32(keyCode); self.modifiers = modifiers }
        var carbonModifiers: UInt32 {
            var m: UInt32 = 0
            if modifiers.contains(.command) { m |= UInt32(cmdKey) }
            if modifiers.contains(.option) { m |= UInt32(optionKey) }
            if modifiers.contains(.control) { m |= UInt32(controlKey) }
            if modifiers.contains(.shift) { m |= UInt32(shiftKey) }
            return m
        }
    }

    private static var handlers: [UInt32: () -> Void] = [:]
    private static var nextID: UInt32 = 1
    private static var installed = false
    private var ref: EventHotKeyRef?
    private let id: UInt32

    init(_ combo: Combo, handler: @escaping () -> Void) {
        id = HotKey.nextID; HotKey.nextID += 1
        HotKey.handlers[id] = handler
        HotKey.installHandler()
        let hkID = EventHotKeyID(signature: OSType(0x4447_4B59), id: id) // "DGKY"
        RegisterEventHotKey(combo.keyCode, combo.carbonModifiers, hkID, GetApplicationEventTarget(), 0, &ref)
    }

    deinit { if let ref { UnregisterEventHotKey(ref) }; HotKey.handlers[id] = nil }

    private static func installHandler() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            DispatchQueue.main.async { HotKey.handlers[hk.id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
