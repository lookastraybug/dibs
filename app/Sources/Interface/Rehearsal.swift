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
        Shortcut.handle(interface.pressed)
        // Other keys than usual, so it never sets off a running copy.
        let accepted = Shortcut.set(TalkKey(code: kVK_ANSI_K, modifiers: TalkKey.kinds.rawValue, letter: "k"))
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
        let before = preferences.talking
        defer {
            preferences.talking = before
            if window.isKeyWindow { mouse(.mouseMoved, at: pointer) }
        }

        let ways: [(String, Talking, (Bool) -> Void)] = [
            ("shortcut", .tap, press), ("shortcut", .hold, press),
            ("trackpad", .tap, touch), ("trackpad", .hold, touch),
        ]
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

    /// Types a recording into a text box of its own while it plays, behind the desktop picture. Needs the typing permission.
    static func typeLive(_ clip: URL, enrollment: URL?, dictation: Dictation, preferences: Preferences, interface: Interface) async throws {
        await dictation.load()
        try await dictation.check([], enrollment: enrollment)
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 520, height: 160), styleMask: .titled, backing: .buffered, defer: false)
        let field = NSTextView(frame: window.contentLayoutRect)
        field.allowsUndo = true
        field.string = "Before. "
        window.contentView = field
        window.level = .init(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        window.center()
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(field)
        field.setSelectedRange(NSRange(location: 8, length: 0))
        (preferences.textAppears, preferences.display) = (.live, .icon)
        dictation.playsInstead = clip
        dictation.toggle()
        let end = ContinuousClock.now + .seconds(try AudioClip(contentsOf: clip).duration)
        var seen = ""
        while .now < end {
            if field.string != seen {
                seen = field.string
                print("  \(seen)\t[\(dictation.livePlace), pill \(interface.overlay.bubble.content)]")
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        dictation.toggle()
        repeat { try await Task.sleep(for: .milliseconds(100)) } while dictation.state != .ready
        print("in the end: \(field.string)|  \(dictation.problem ?? "no problem")")
        field.undoManager?.undo()
        print("after one undo: \(field.string)|")
    }

    /// Goes through the settings: the page, hiding the icon, and opening the app again. Run `open` on the app when it says so.
    static func settings(dictation: Dictation, preferences: Preferences, interface: Interface) async throws {
        dictation.pretend(.ready)
        let window = interface.settings
        for theme in Theme.allCases {
            preferences.theme = theme
            window.showInFront()
            try await Task.sleep(for: .seconds(1))
            print("\(theme.label): height \(Int(window.frame.height)), fully on screen \(NSScreen.screens.contains { $0.frame.contains(window.frame) })")
        }
        preferences.theme = .native
        window.close()
        let before = preferences.display
        preferences.display = .icon
        preferences.showsInMenuBar = false
        try await Task.sleep(for: .seconds(0.5))
        print("hidden: icon \(interface.item.isVisible), shows \(preferences.display) instead")
        interface.item.isVisible = true  // Like someone putting it back from outside.
        try await Task.sleep(for: .seconds(0.5))
        print("back: setting \(preferences.showsInMenuBar)")
        preferences.showsInMenuBar = false
        preferences.display = .icon
        print("icon only chosen while hidden: icon \(interface.item.isVisible), setting \(preferences.showsInMenuBar)")
        preferences.showsInMenuBar = false
        print("OPEN")
        fflush(stdout)
        for _ in 0..<100 where !window.isVisible { try await Task.sleep(for: .milliseconds(100)) }
        print("opened again: settings \(window.isVisible), icon \(interface.item.isVisible)")
        preferences.showsInMenuBar = true
        preferences.display = before
    }

    /// Stops a dictation with a click on the pill, then clicks a message. Only this app gets the clicks, so it needs no
    /// permission. The pointer is made up too. The app in front has to stay in front.
    static func click(through clip: URL, enrollment: URL?, dictation: Dictation, preferences: Preferences, interface: Interface) async throws {
        await dictation.load()
        try await dictation.check([], enrollment: enrollment)
        let before = preferences.display
        preferences.display = .pill
        defer { preferences.display = before }
        let pill = interface.overlay.bubblePanel
        func inFront() -> String { NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "none" }
        func point(at place: CGPoint) async throws -> Bool {
            pill.pointer = { place }
            try await Task.sleep(for: .seconds(0.3))
            return NSWindow.windowNumber(at: place, belowWindowWithWindowNumber: 0) == pill.panel.windowNumber
        }
        func click(atEnd: Bool = false) async throws {
            let frame = pill.bubbleFrame, place = CGPoint(x: atEnd ? frame.maxX - 24 : frame.midX, y: frame.midY)
            print("  takes clicks beside it: \(try await point(at: CGPoint(x: frame.minX - 30, y: frame.midY))), on it: \(try await point(at: place))")
            let front = inFront()
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let event = NSEvent.mouseEvent(
                    with: type, location: pill.panel.convertPoint(fromScreen: place), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: pill.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                NSApp.postEvent(event, atStart: false)
                try await Task.sleep(for: .milliseconds(80))
            }
            print("  app in front stayed: \(front == inFront()), pill took the keyboard: \(pill.panel.isKeyWindow)")
        }

        dictation.playsInstead = clip
        dictation.toggle()
        try await Task.sleep(for: .seconds(AudioClip(contentsOf: clip).duration))
        print("pill, while \(dictation.state)")
        try await click()
        print("  then: \(dictation.state)")
        while dictation.state == .transcribing { try await Task.sleep(for: .milliseconds(100)) }
        print("  text: \(dictation.lastText ?? "none")")
        dictation.notify("Did not recognize your voice.", .setUpVoice)
        try await Task.sleep(for: .seconds(1))
        print("message")
        try await click()
        try await Task.sleep(for: .seconds(0.5))
        print("  then open: \(NSApp.windows.filter { $0.isVisible && !$0.title.isEmpty }.map(\.title))")
        dictation.notify("You switched apps.", .copyText)
        try await Task.sleep(for: .seconds(6))
        print("a message with an action, after 6 s: \(interface.overlay.bubble.content)")
        try await click(atEnd: true)
        print("  closed: \(interface.overlay.bubble.content)")
        dictation.notify("Heard nothing.", nil)
        try await Task.sleep(for: .seconds(6))
        print("a message without one, after 6 s: \(interface.overlay.bubble.content)")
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

    /// Tries the download again after each stop, as Try Again would, and says how far each try got.
    static func downloadAgain(_ dictation: Dictation) async {
        func tell(_ text: String) { print(Date.now.formatted(date: .omitted, time: .standard), text) }
        await dictation.load()
        let watch = Task {
            var last = -1
            while !Task.isCancelled {
                let now = Int((dictation.download.progress ?? -0.1) * 10) * 10
                if now != last, now >= 0 { tell("\(now)%") }
                last = now
                try? await Task.sleep(for: .milliseconds(200))
            }
        }
        for _ in 0..<10 where dictation.state == .needsModels {
            await dictation.getModels()
            tell("\(dictation.state), \(dictation.problem ?? "no problem")")
            let menu = StatusMenu(dictation: dictation, preferences: Preferences(), openSettings: {}, openSetup: {})
            menu.menuNeedsUpdate(menu.menu)
            tell("menu: \(menu.menu.items.prefix(3).map(\.title))")
            try? await Task.sleep(for: .seconds(4))
        }
        watch.cancel()
    }

    /// Shows every look of the edge glow for a few seconds. It lets clicks through and takes no keys.
    static func showGlow() async {
        let glow = EdgeGlow()
        // A picture of it too, since the screen cannot be captured.
        if let screen = NSScreen.main, let near = EdgeGlow.draw(EdgeGlow.outline(of: screen), size: screen.frame.size, scale: 1, color: .systemBlue, strength: 1)?.near,
            let png = NSBitmapImageRep(cgImage: near).representation(using: .png, properties: [:]) {
            let file = FileManager.default.temporaryDirectory.appending(path: "glow.png")
            try? png.write(to: file)
            print("picture: \(file.path)")
        }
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

    /// For each app that is open, finds places to type and places that are not, and asks the same question a trackpad
    /// press asks at the middle of each. Reads only: no clicks, no typing, nothing brought forward.
    static func textFields() async {
        print("trusted:", AXIsProcessTrusted())
        let textRoles: Set<String> = [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, "AXSearchField"]
        let otherRoles: Set<String> = [kAXButtonRole, kAXStaticTextRole, kAXImageRole, kAXCheckBoxRole, "AXLink"]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.processIdentifier != getpid() {
            let name = app.localizedName ?? "?"
            TextBox.wake(app.processIdentifier)
            try? await Task.sleep(for: .milliseconds(500))
            let root = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(root, 0.5)
            var fields: [CGRect] = [], others: [CGRect] = []
            var seen = 0
            func walk(_ element: AXUIElement, _ depth: Int) {
                seen += 1
                guard depth < 40, seen < 6000, fields.count < 6 || others.count < 6 else { return }
                let role = attribute(kAXRoleAttribute, element) as? String ?? ""
                let subrole = attribute(kAXSubroleAttribute, element) as? String
                let screen = NSScreen.screens.reduce(CGRect.null) { $0.union($1.frame) }
                if let frame = frame(element), frame.width > 30, frame.height > 12, frame.minY >= 0, screen.contains(CGPoint(x: frame.midX, y: frame.midY)) {
                    if textRoles.contains(role), subrole != kAXSecureTextFieldSubrole, fields.count < 6 { fields.append(frame) }
                    if otherRoles.contains(role), attribute("AXEditableAncestor", element) == nil, others.count < 6 { others.append(frame) }
                }
                for child in (attribute(kAXChildrenAttribute, element) as? [AXUIElement]) ?? [] { walk(child, depth + 1) }
            }
            for window in (attribute(kAXWindowsAttribute, root) as? [AXUIElement]) ?? [] { walk(window, 0) }
            let found = fields.filter { TextUnderPointer.isText(atTop: CGPoint(x: $0.midX, y: $0.midY), in: root) }.count
            let wrong = others.filter { TextUnderPointer.isText(atTop: CGPoint(x: $0.midX, y: $0.midY), in: root) }.count
            for frame in fields where !TextUnderPointer.isText(atTop: CGPoint(x: frame.midX, y: frame.midY), in: root) {
                print("  missed:", frame, TextUnderPointer.explain(atTop: CGPoint(x: frame.midX, y: frame.midY), in: root))
            }
            for frame in others where TextUnderPointer.isText(atTop: CGPoint(x: frame.midX, y: frame.midY), in: root) {
                print("  wrong:", TextUnderPointer.explain(atTop: CGPoint(x: frame.midX, y: frame.midY), in: root))
            }
            print("\(name)\tfields \(found)/\(fields.count)\tnot text wrongly accepted \(wrong)/\(others.count)")
        }
    }

    private static func attribute(_ name: String, _ element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private static func frame(_ element: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero, size = CGSize.zero
        guard let place = attribute(kAXPositionAttribute, element), let extent = attribute(kAXSizeAttribute, element),
            AXValueGetValue(place as! AXValue, .cgPoint, &origin), AXValueGetValue(extent as! AXValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }
}
