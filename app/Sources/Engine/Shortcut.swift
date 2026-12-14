import AppKit
import Carbon.HIToolbox

/// Option-Space from any app. Needs no permission.
enum Shortcut {
    static let name = "⌥ Space"
    private static var action: () -> Void = {}

    static func register(_ action: @escaping () -> Void) {
        self.action = action
        var pressed = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, _, _ in
            MainActor.assumeIsolated { Shortcut.action() }
            return noErr
        }, 1, &pressed, nil, nil)
        var reference: EventHotKeyRef?
        RegisterEventHotKey(
            UInt32(kVK_Space), UInt32(optionKey), EventHotKeyID(signature: 0x4C4F_434B, id: 1),
            GetEventDispatcherTarget(), 0, &reference)
    }
}

/// A deep press on the trackpad, in any app.
enum TrackpadPress {
    private static var isDeep = false
    private static var monitors: [Any] = []

    static func watch(_ action: @escaping () -> Void) {
        let handle = { (event: NSEvent) in
            let deep = event.stage >= 2
            if deep && !isDeep { action() }
            isDeep = deep
        }
        monitors = [
            NSEvent.addGlobalMonitorForEvents(matching: .pressure, handler: handle),
            NSEvent.addLocalMonitorForEvents(matching: .pressure) { handle($0); return $0 },
        ].compactMap(\.self)
    }
}
