import AppKit
import Carbon.HIToolbox

/// A key to talk with: one held alone, such as fn or the right ⌥, or a combination.
nonisolated struct TalkKey: Codable, Equatable, Sendable {
    var code: Int
    var modifiers: UInt
    /// The letter on it, in lower case. Nothing for keys without one.
    var letter = ""

    static let optionSpace = TalkKey(code: kVK_Space, modifiers: NSEvent.ModifierFlags.option.rawValue, letter: " ")
    static let fn = TalkKey(code: kVK_Function, modifiers: 0)
    private static let signs: [(flag: NSEvent.ModifierFlags, sign: String, carbon: Int)] = [
        (.control, "⌃", controlKey), (.option, "⌥", optionKey), (.shift, "⇧", shiftKey), (.command, "⌘", cmdKey),
    ]
    static let kinds: NSEvent.ModifierFlags = [.control, .option, .shift, .command]

    private static let lone: [Int: (flag: NSEvent.ModifierFlags, name: String)] = [
        kVK_Function: (.function, "🌐 fn"),
        kVK_Control: (.control, "Left ⌃"), kVK_RightControl: (.control, "Right ⌃"),
        kVK_Option: (.option, "Left ⌥"), kVK_RightOption: (.option, "Right ⌥"),
        kVK_Shift: (.shift, "Left ⇧"), kVK_RightShift: (.shift, "Right ⇧"),
        kVK_Command: (.command, "Left ⌘"), kVK_RightCommand: (.command, "Right ⌘"),
    ]
    private static let named = [
        kVK_Space: "Space", kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_LeftArrow: "←", kVK_RightArrow: "→",
        kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5",
        kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19",
    ]

    /// Whether it is a modifier that is held by itself.
    var isLone: Bool { Self.lone[code] != nil }
    /// The flag that says whether a lone key is down.
    var flag: NSEvent.ModifierFlags { Self.lone[code]?.flag ?? [] }
    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    var label: String {
        if let lone = Self.lone[code] { return lone.name }
        let signs = Self.signs.filter { flags.contains($0.flag) }.map(\.sign).joined()
        let key = Self.named[code] ?? letter.uppercased()
        return key.count > 1 && !signs.isEmpty ? "\(signs) \(key)" : signs + key
    }

    fileprivate var carbonModifiers: Int { Self.signs.filter { flags.contains($0.flag) }.reduce(0) { $0 | $1.carbon } }

    /// Letters alone would fire while typing. Function keys are fine.
    var isUsable: Bool { isLone || !flags.intersection([.control, .option, .command]).isEmpty || Self.named[code]?.hasPrefix("F") == true }
}

/// The key combination, from any app. Needs no permission.
enum Shortcut {
    private static var onChange: (_ isDown: Bool) -> Void = { _ in }
    private static var isListening = false
    private static var registered: EventHotKeyRef?

    static func handle(_ onChange: @escaping (_ isDown: Bool) -> Void) { self.onChange = onChange }

    /// Returns whether macOS accepted it. Another app may have it already.
    static func set(_ key: TalkKey?) -> Bool {
        if let registered { UnregisterEventHotKey(registered) }
        registered = nil
        guard let key, !key.isLone else { return true }
        listen()
        return RegisterEventHotKey(
            UInt32(key.code), UInt32(key.carbonModifiers), EventHotKeyID(signature: 0x4C4F_434B, id: 1),
            GetEventDispatcherTarget(), 0, &registered) == noErr
    }

    private static func listen() {
        guard !isListening else { return }
        isListening = true
        let kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            let isDown = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated { Shortcut.onChange(isDown) }
            return noErr
        }, kinds.count, kinds, nil, nil)
    }
}
