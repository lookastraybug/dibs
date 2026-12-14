import AppKit
import Carbon.HIToolbox
import LockCore

/// Tries the whole app with a recording: real shortcut keys, a real long press, the real steps in between, and real
/// typing into a text field of its own. It stops as soon as another app comes to the front. Needs the typing permission.
enum Rehearsal {
    private struct Interrupted: Error {}

    static func run(
        _ clips: [URL], enrollment: URL?, dictation: Dictation, preferences: Preferences, interface: Interface
    ) async throws {
        let accepted = Shortcut.register(key: kVK_ANSI_K, modifiers: controlKey | optionKey | shiftKey | cmdKey, interface.pressed)
        print("shortcut accepted: \(accepted), typing allowed: \(dictation.canType)")
        press(true); press(false)
        try await Task.sleep(for: .seconds(0.5))
        print("pressed while loading: \(dictation.state)")
        await dictation.load()
        try await dictation.check([], enrollment: enrollment)

        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 520, height: 160), styleMask: .titled, backing: .buffered, defer: false)
        let field = NSTextView(frame: window.contentLayoutRect)
        window.contentView = field
        window.level = .floating
        window.center()
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(field)
        try await Task.sleep(for: .seconds(1))

        print("menu and settings on screen: \(try await interface.showWindows())")

        let pointer = NSEvent.mouseLocation
        let middle = CGPoint(x: window.frame.midX, y: window.frame.midY)
        func touch(_ isDown: Bool) { mouse(isDown ? .leftMouseDown : .leftMouseUp, at: middle) }
        // macOS keeps new windows behind the app in use, so click it like a person would.
        guard NSWindow.windowNumber(at: middle, belowWindowWithWindowNumber: 0) == window.windowNumber else { throw Interrupted() }
        touch(true)
        touch(false)
        try await Task.sleep(for: .seconds(0.5))
        TrackpadPress.handle(interface.pressed)
        TrackpadPress.setEnabled(true)
        let before = (preferences.talking, preferences.display)
        preferences.display = .pill
        defer {
            (preferences.talking, preferences.display) = before
            if window.isKeyWindow { mouse(.mouseMoved, at: pointer) }
        }

        let ways: [(String, Talking, (Bool) -> Void)] = [
            ("shortcut", .tap, press), ("shortcut", .hold, press),
            ("trackpad", .tap, touch), ("trackpad", .hold, touch),
        ]
        if let clip = clips.first {  // Stops with a click on the pill. The field has to keep the keyboard.
            field.string = ""
            dictation.playsInstead = clip
            preferences.talking = .tap
            press(true); press(false)
            try await Task.sleep(for: .seconds(0.6 + AudioClip(contentsOf: clip).duration))
            let pill = interface.overlay.bubblePanel
            let middle = CGPoint(x: pill.bubbleFrame.midX, y: pill.bubbleFrame.midY)
            print("clicks pass beside the pill: \(pill.panel.ignoresMouseEvents)")
            mouse(.mouseMoved, at: middle)
            try await Task.sleep(for: .seconds(0.2))
            guard window.isKeyWindow, !pill.panel.ignoresMouseEvents else { throw Interrupted() }
            mouse(.leftMouseDown, at: middle)
            mouse(.leftMouseUp, at: middle)
            try await Task.sleep(for: .seconds(0.3))
            print("after a click on the pill: \(dictation.state), field still has the keyboard: \(window.isKeyWindow)")
            while dictation.state == .transcribing { try await Task.sleep(for: .milliseconds(100)) }
            try await Task.sleep(for: .seconds(0.3))
            print("typed: \(field.string)")
            mouse(.mouseMoved, at: CGPoint(x: window.frame.midX, y: window.frame.midY))
            if dictation.state == .listening { dictation.toggle(); try await Task.sleep(for: .seconds(5)) }
        }
        for clip in clips {
            for (name, talking, set) in ways {
                guard window.isKeyWindow, NSApp.isActive else { throw Interrupted() }
                field.string = ""
                dictation.playsInstead = clip
                preferences.talking = talking
                set(true)
                try await Task.sleep(for: .seconds(0.6))
                if talking == .tap { set(false) }
                try await Task.sleep(for: .seconds(AudioClip(contentsOf: clip).duration))
                let during = dictation.state
                if talking == .tap { set(true) }
                if talking == .tap, name == "trackpad" { try await Task.sleep(for: .seconds(0.6)) }
                set(false)
                let deadline = ContinuousClock.now + .seconds(20)
                try await Task.sleep(for: .milliseconds(100))
                while dictation.state != .ready, .now < deadline { try await Task.sleep(for: .milliseconds(100)) }
                try await Task.sleep(for: .seconds(0.3))
                print("\(clip.lastPathComponent)\t\(name), \(talking.label)\t\(during)\t\(dictation.problem ?? "no problem")\ttyped: \(field.string)")
            }
        }
    }

    /// The first launch, for real: cancelled early, then to the end.
    static func getModels(_ dictation: Dictation) async {
        func tell(_ text: String) { print(Date.now.formatted(date: .omitted, time: .standard), text) }
        await dictation.load()
        tell("\(dictation.state)")
        async let first: Void = dictation.getModels()
        try? await Task.sleep(for: .seconds(8))
        tell("at \(dictation.download.progress ?? -1), cancelling")
        dictation.download.cancel()
        await first
        tell("\(dictation.state) \(dictation.problem ?? "no problem")")
        let watch = Task {
            var last = -1
            while !Task.isCancelled {
                let now = dictation.download.isPreparing ? 100 : Int((dictation.download.progress ?? 0) * 10) * 10
                if now != last { tell("\(now)%") }
                last = now
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        await dictation.getModels()
        watch.cancel()
        tell("\(dictation.state) \(dictation.problem ?? "no problem")")
    }

    /// Shows every look of the edge glow for a few seconds. It lets clicks through and takes no keys.
    static func showGlow() async {
        let glow = EdgeGlow()
        for look in [EdgeGlow.Look.me, .quiet, .me, .off] {
            let before = clock()
            glow.show(look)
            try? await Task.sleep(for: .seconds(4))
            print("\(look): \(Double(clock() - before) / Double(CLOCKS_PER_SEC) / 4 * 100)% processor")
        }
    }

    private static func press(_ isDown: Bool) {
        let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(kVK_ANSI_K), keyDown: isDown)
        event?.flags = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
        event?.post(tap: .cghidEventTap)
    }

    /// `point` has its origin at the bottom left, like windows do.
    private static func mouse(_ type: CGEventType, at point: CGPoint) {
        let flipped = CGPoint(x: point.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - point.y)
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: flipped, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
}
