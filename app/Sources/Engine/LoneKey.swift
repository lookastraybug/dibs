import AppKit

/// Tells a key held or tapped by itself from one that is part of a combination.
nonisolated struct LonePress {
    static let delay = Duration.milliseconds(200)
    private(set) var isDown = false
    private(set) var isHeld = false

    mutating func down() { isDown = true }

    /// Another key or a click. Before the delay it means this was never for us.
    mutating func other() { if !isHeld { isDown = false } }

    /// Call once `delay` has passed. Returns whether it is still held alone.
    mutating func waited() -> Bool {
        guard isDown, !isHeld else { return false }
        isHeld = true
        return true
    }

    /// Returns what just ended, if it was for us.
    mutating func up() -> (wasHeld: Bool, wasTap: Bool) {
        defer { self = LonePress() }
        return (isHeld, isDown && !isHeld)
    }
}

/// Watches one modifier, such as fn, in any app. It only looks, so the key keeps working everywhere else. Needs the
/// same permission as typing.
enum LoneKey {
    private static var onChange: (_ isDown: Bool) -> Void = { _ in }
    private static var key: TalkKey?
    /// Starts when held, or when tapped.
    private static var isTap = false
    private static var watching: [Any] = []
    private static var press = LonePress()
    private static var waiting: Task<Void, Never>?

    static func handle(_ onChange: @escaping (_ isDown: Bool) -> Void) { self.onChange = onChange }

    static func watch(_ key: TalkKey?, isTap: Bool) {
        lift()
        watching.forEach(NSEvent.removeMonitor)
        watching = []
        self.key = key
        self.isTap = isTap
        guard key != nil else { return }
        let kinds: NSEvent.EventTypeMask = [.flagsChanged, .keyDown, .leftMouseDown, .rightMouseDown]
        // One for other apps, and one for the windows of this app.
        if let others = NSEvent.addGlobalMonitorForEvents(matching: kinds, handler: { event in MainActor.assumeIsolated { received(event) } }) {
            watching.append(others)
        }
        if let own = NSEvent.addLocalMonitorForEvents(matching: kinds, handler: { event in
            MainActor.assumeIsolated { received(event) }
            return event
        }) { watching.append(own) }
    }

    static func received(_ event: NSEvent) {
        guard let key else { return }
        guard event.type == .flagsChanged, Int(event.keyCode) == key.code else { return press.other() }
        let others = TalkKey.kinds.union(.function).subtracting(key.flag)
        if event.modifierFlags.contains(key.flag), !press.isDown, !press.isHeld {
            guard event.modifierFlags.isDisjoint(with: others) else { return }
            press.down()
            guard !isTap else { return }
            waiting = Task {
                try? await Task.sleep(for: LonePress.delay)
                if !Task.isCancelled, press.waited() { onChange(true) }
            }
        } else { lift() }
    }

    private static func lift() {
        waiting?.cancel()
        let ended = press.up()
        if ended.wasHeld { onChange(false) }
        if ended.wasTap, isTap {
            onChange(true)
            onChange(false)
        }
    }
}

/// What macOS itself does with the 🌐 key. Only System Settings can change it.
enum GlobeKey {
    static var isFree: Bool {
        CFPreferencesCopyAppValue("AppleFnUsageType" as CFString, "com.apple.HIToolbox" as CFString) as? Int == 0
    }

    static func openSettings() {
        if let page = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") { NSWorkspace.shared.open(page) }
    }
}
