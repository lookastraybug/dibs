import AppKit

/// Types into whatever app is in front, without touching the clipboard.
enum Typing {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the system's own request, which leads to the right page in System Settings.
    static func askPermission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    static func type(_ text: String) async {
        for piece in pieces(of: text) {
            for event in events(for: piece) { event.post(tap: .cghidEventTap) }
            // Some apps drop letters that arrive all at once.
            try? await Task.sleep(for: .milliseconds(4))
        }
    }

    /// One event carries at most 20 UTF-16 units.
    static func pieces(of text: String) -> [String] {
        text.reduce(into: [""]) { pieces, character in
            if pieces[pieces.count - 1].utf16.count + character.utf16.count > 20 { pieces.append("") }
            pieces[pieces.count - 1].append(character)
        }
    }

    static func events(for piece: String) -> [CGEvent] {
        let units = Array(piece.utf16)
        return [true, false].compactMap { down in
            let event = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: down)
            event?.flags = []  // The shortcut's keys may still be held down.
            event?.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            return event
        }
    }
}
