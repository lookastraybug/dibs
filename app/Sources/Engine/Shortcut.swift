import Carbon.HIToolbox

/// Option-Space from any app. Needs no permission.
enum Shortcut {
    static let name = "⌥ Space"
    private static var onChange: (_ isDown: Bool) -> Void = { _ in }

    /// Returns whether macOS accepted the shortcut. A rehearsal uses other keys, so it never sets off a running copy.
    static func register(
        key: Int = kVK_Space, modifiers: Int = optionKey, _ onChange: @escaping (_ isDown: Bool) -> Void
    ) -> Bool {
        self.onChange = onChange
        let kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            let isDown = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated { Shortcut.onChange(isDown) }
            return noErr
        }, kinds.count, kinds, nil, nil)
        var reference: EventHotKeyRef?
        return RegisterEventHotKey(
            UInt32(key), UInt32(modifiers), EventHotKeyID(signature: 0x4C4F_434B, id: 1),
            GetEventDispatcherTarget(), 0, &reference) == noErr
    }
}
