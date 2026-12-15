import AppKit

/// Types into whatever app is in front, without touching the clipboard.
enum Typing {
    static var isAllowed: Bool { AXIsProcessTrusted() }

    /// Shows the system's own request, which leads to the right page in System Settings.
    static func askPermission() {
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    /// Straight to the switch for Dibs, for when it was turned off later.
    static func openSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    /// Into the app in front, or only into `app`, so nothing lands anywhere else.
    static func type(_ text: String, in app: pid_t? = nil) async {
        for piece in pieces(of: text) {
            for event in events(for: piece) { send(event, to: app) }
            // Some apps drop letters that arrive all at once.
            try? await Task.sleep(for: .milliseconds(4))
        }
    }

    /// Takes out what is selected.
    static func delete(in app: pid_t) {
        for down in [true, false] {
            guard let event = CGEvent(keyboardEventSource: nil, virtualKey: 51, keyDown: down) else { continue }
            event.flags = []
            send(event, to: app)
        }
    }

    private static func send(_ event: CGEvent, to app: pid_t?) {
        if let app { event.postToPid(app) } else { event.post(tap: .cghidEventTap) }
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
