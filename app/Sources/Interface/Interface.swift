import SwiftUI

/// The menu bar icon, the windows, and what opens them.
final class Interface: NSObject, NSWindowDelegate, NSApplicationDelegate {
    private let dictation: Dictation
    private let preferences: Preferences
    let overlay: Overlay
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private lazy var menu = StatusMenu(dictation: dictation, preferences: preferences) { [weak self] in
        self?.settings.showInFront()
    } openSetup: { [weak self] in
        self?.openSetup()
    }
    private let setup: Setup
    private var hasOfferedSetup = false
    private var hadModelsMissing = false
    private let login = LoginItem()
    private var watchingIcon: NSKeyValueObservation?
    private(set) lazy var settings = {
        let window = SettingsWindow(dictation: dictation, preferences: preferences, login: login) { [weak self] in
            self?.openSetup(only: .voice)
        }
        window.setFrameAutosaveName("Settings")
        return window
    }()
    private lazy var setupWindow = {
        let window = SetupWindow(title: "Set Up Dibs", SetupView(setup: setup, preferences: preferences))
        window.delegate = self
        setup.close = { [weak window] in window?.close() }
        window.move = { [setup, preferences] in setup.move(by: $0, in: preferences) }
        return window
    }()

    init(dictation: Dictation, preferences: Preferences) {
        self.dictation = dictation
        self.preferences = preferences
        setup = Setup(dictation: dictation)
        overlay = Overlay(dictation: dictation, preferences: preferences)
        super.init()
        dictation.notify = { [weak self] text, remedy in
            self?.overlay.notice(text, label: remedy?.label, action: remedy.map { remedy in { self?.act(on: remedy) } })
        }
        item.menu = menu.menu
        makeMainMenu()
        NSApp.delegate = self
        // The icon can be dragged out of the menu bar with ⌘, like the system's own.
        item.behavior = .removalAllowed
        follow({ [preferences] in preferences.showsInMenuBar }) { [item] in item.isVisible = $0 }
        watchingIcon = item.observe(\.isVisible) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.iconChanged() }
        }
        follow({ [dictation] in dictation.icon }) { [weak self, dictation] icon in
            self?.item.button?.image = NSImage(named: icon)
            self?.item.button?.setAccessibilityLabel("Dibs, \(dictation.status)")
        }
        follow({ [preferences] in preferences.textAppears == .live }) { [dictation] in dictation.showsLiveText = $0 }
        follow({ [preferences] in preferences.display == .glow }) { [dictation, overlay] isGlow in
            dictation.tellsVoicesApart = isGlow
            if isGlow { overlay.glow.prepare() }
        }
        follow({ [preferences] in preferences.theme }) { [weak self] theme in
            guard let self else { return }
            overlay.glow.color = theme.colors.accent
            if preferences.display == .glow { overlay.glow.prepare() }
            settings.dress(in: theme)
            setupWindow.dress(in: theme)
        }
        follow({ [dictation] in dictation.livePlace }) { [overlay] _ in overlay.update() }
        follow({ [dictation] in dictation.hearsSomeoneElse }) { [overlay] _ in overlay.updateGlow() }
        follow({ [dictation] in dictation.state }) { [weak self] state in
            self?.overlay.update()
            // Once per launch, or closing the window would bring it back.
            if state == .needsModels || state == .needsVoice, self?.hasOfferedSetup == false {
                self?.hasOfferedSetup = true
                self?.openSetup()
            }
        }
        // A download that stops in the background says so, with a way to go on.
        follow({ [dictation] in dictation.state == .needsModels ? dictation.problem : nil }) { [weak self] problem in
            guard let self, let problem, !setupWindow.isVisible else { return }
            overlay.notice(problem, label: "Try Again") { [dictation] in Task { await dictation.getModels() } }
        }
        // A download that went on in the background says when Dibs can be used, and offers a first try.
        follow({ [dictation] in dictation.state }) { [weak self] state in
            guard let self else { return }
            if state == .needsModels { hadModelsMissing = true }
            guard state == .ready, hadModelsMissing else { return }
            hadModelsMissing = false
            guard !setupWindow.isVisible else { return }
            if dictation.hasTried {
                overlay.notice("Dibs is ready.")
            } else {
                overlay.notice("Dibs is ready.", label: "Try It") { [weak self] in self?.openSetup(only: .tryIt) }
            }
        }
    }

    private func iconChanged() {
        if preferences.showsInMenuBar != item.isVisible { preferences.showsInMenuBar = item.isVisible }
    }

    func listenForTriggers() {
        Shortcut.handle(pressed)
        LoneKey.handle(pressed)
        TrackpadPress.handle(pressed)
        TrackpadPress.onHint = { [overlay] in overlay.hint($0) }
        TrackpadPress.accepts = { [preferences] point in
            guard preferences.onlyInTextFields else { return true }
            // Asking Accessibility about a window of Dibs itself would run its views off the main thread.
            let window = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)
            if NSApp.windows.contains(where: { $0.windowNumber == window }) { return false }
            return await TextUnderPointer.isText(at: point, screenHeight: NSScreen.screens.first?.frame.maxY ?? 0)
        }
        // While a new key is being chosen, the old one does nothing.
        follow({ [preferences] in preferences.isChoosingKey ? nil : preferences.keys.first { !$0.isLone } }) { [overlay] key in
            if !Shortcut.set(key), let key { overlay.notice("Another app uses \(key.label).") }
        }
        follow({ [preferences, dictation] in
            let key = dictation.canType && !preferences.isChoosingKey ? preferences.keys.first(where: \.isLone) : nil
            return key.map { Lone(key: $0, isTap: preferences.talking == .tap) }
        }) { LoneKey.watch($0?.key, isTap: $0?.isTap ?? false) }
        follow({ [dictation, preferences] in preferences.trigger == .trackpad && dictation.canType }) { TrackpadPress.setEnabled($0) }
    }

    func pressed(_ isDown: Bool) {
        // Until the models are in, the keys say how far the download is instead of failing.
        if dictation.state == .needsModels, let progress = dictation.download.progress {
            if isDown { overlay.notice("Still downloading, \(progress.formatted(.percent.precision(.fractionLength(0)))).") }
            return
        }
        if isDown, dictation.state == .needsVoice || dictation.state == .needsModels { openSetup() }
        switch preferences.talking {
        case .tap: if isDown { dictation.toggle() }
        case .hold: isDown ? dictation.hold() : dictation.release()
        }
    }

    private func act(on remedy: Remedy) {
        switch remedy {
        case .getModels: openSetup()
        case .setUpVoice: openSetup(only: dictation.state != .needsVoice ? .voice : nil)
        case .allowTyping:
            Typing.openSettings()
            if dictation.lastText != nil {
                overlay.notice("Your text was not typed.", label: Remedy.copyText.label) { [dictation] in dictation.copyLastText() }
            }
        case .copyText: dictation.copyLastText()
        case .tryAgain: Task { await dictation.load() }
        }
    }

    private func openSetup(only: Setup.Step? = nil) {
        setup.open(only: only)
        setupWindow.title = switch only {
        case .voice: "My Voice"
        case .tryIt: "Try Dibs"
        default: "Set Up Dibs"
        }
        setupWindow.showInFront()
    }

    /// Opens the settings for a moment. Returns what the menu offers, and whether the settings were fully on screen.
    func showWindows() async throws -> (menu: [String], settings: Bool) {
        menu.menuNeedsUpdate(menu.menu)
        settings.showInFront()
        try await Task.sleep(for: .seconds(0.5))
        defer { settings.close() }
        let isShown = settings.isVisible && NSScreen.screens.contains { $0.frame.contains(settings.frame) }
        return (menu.menu.items.map(\.title), isShown)
    }

    /// An app without a menu bar of its own still needs one for these keys.
    private func makeMainMenu() {
        let keys = NSMenu()
        keys.addItem(withTitle: "About Dibs", action: #selector(showCredits), keyEquivalent: "").target = self
        keys.addItem(.separator())
        keys.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        keys.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        keys.addItem(withTitle: "Quit Dibs", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        let main = NSMenu()
        main.addItem(withTitle: "Dibs", action: nil, keyEquivalent: "").submenu = keys
        NSApp.mainMenu = main
    }

    @objc private func openSettings() { settings.showInFront() }
    @objc private func showCredits() {
        settings.showInFront()
        NotificationCenter.default.post(name: .showAbout, object: true)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Without an icon, this is the only sign that Dibs opened.
        if !preferences.showsInMenuBar, !LoginItem.isLaunching, !setupWindow.isVisible { settings.showInFront() }
    }

    /// Opened again while it runs. This is the way back when the icon is hidden.
    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if dictation.state == .needsModels || dictation.state == .needsVoice { openSetup() } else { settings.showInFront() }
        return false
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === setupWindow {
            dictation.cancelVoice()
            dictation.isTrying = false
        }
    }
}

private nonisolated struct Lone: Equatable {
    var key: TalkKey
    var isTap: Bool
}

/// Escape closes it, which also stops the recording. The arrow keys change the choice of a step.
final class SetupWindow: NSWindow {
    var move: (Int) -> Void = { _ in }

    override func cancelOperation(_ sender: Any?) { performClose(sender) }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 123: move(-1)
        case 124: move(1)
        default: super.keyDown(with: event)
        }
    }
}

extension NSWindow {
    /// A standard window that fits its content.
    convenience init(title: String, _ content: some View) {
        let host = NSHostingController(rootView: content)
        host.sizingOptions = .preferredContentSize
        self.init(contentViewController: host)
        self.title = title
        styleMask = [.titled, .closable]
        isReleasedWhenClosed = false
        center()
    }

    /// The themes draw their own background, up to the top edge.
    func dress(in theme: Theme) {
        titlebarAppearsTransparent = theme != .native
        titlebarSeparatorStyle = theme == .native ? .automatic : .none
        if theme == .native { styleMask.remove(.fullSizeContentView) } else { styleMask.insert(.fullSizeContentView) }
        isOpaque = theme != .sky
        backgroundColor = theme == .sky ? .clear : .windowBackgroundColor
        guard let settings = self as? SettingsWindow else { return }
        settings.titlebarAppearsTransparent = true  // Its page starts with the icon, so no line above it.
        settings.titlebarSeparatorStyle = .none
        settings.fit()
        Task { settings.fit() }  // The title bar may only take its new place now.
    }

    func showInFront() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
    }
}

/// Runs `change` now and whenever `value` becomes something else.
private func follow<Value: Equatable & Sendable>(
    _ value: @escaping @MainActor () -> Value, last: Value? = nil, _ change: @escaping @MainActor (Value) -> Void
) {
    let current = value()
    if current != last { change(current) }
    _ = withObservationTracking(value) {
        Task { @MainActor in follow(value, last: current, change) }
    }
}
