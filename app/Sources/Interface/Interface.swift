import SwiftUI

/// The menu bar icon, the windows, and what opens them.
final class Interface: NSObject, NSWindowDelegate {
    private let dictation: Dictation
    private let preferences: Preferences
    private let overlay: Overlay
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private var menuClosed = Date.distantPast

    private lazy var menu = SoftWindow(movable: false) { window in
        Popover(dictation: dictation, preferences: preferences) { [weak self, weak window] in
            window?.close()
            self?.settings.showInFront()
        } openWelcome: { [weak self, weak window] in
            window?.close()
            self?.welcome.showInFront()
        }
    }
    private lazy var settings = SoftWindow(movable: true) { window in
        SettingsWindow(dictation: dictation, preferences: preferences, window: window) { [weak self] in self?.voice.showInFront() }
    }
    private lazy var welcome = SoftWindow(movable: true) { window in WelcomeWindow(dictation: dictation, window: window) }
    private lazy var voice = {
        let window = SoftWindow(movable: true) { window in VoiceWindow(dictation: dictation, window: window) }
        window.delegate = self
        return window
    }()

    init(dictation: Dictation, preferences: Preferences) {
        self.dictation = dictation
        self.preferences = preferences
        overlay = Overlay(dictation: dictation, preferences: preferences)
        super.init()
        dictation.notify = { [overlay] in overlay.notice($0) }
        item.button?.target = self
        item.button?.action = #selector(toggleMenu)
        follow({ [dictation] in dictation.symbol }) { [weak self] symbol in
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: dictation.status)
            let red = NSImage.SymbolConfiguration(paletteColors: [.systemRed])
            self?.item.button?.image = symbol == "mic.fill" ? image?.withSymbolConfiguration(red) : image
        }
        follow({ [preferences] in preferences.textAppears == .live }) { [dictation] in dictation.showsLiveText = $0 }
        follow({ [preferences] in preferences.display == .glow }) { [dictation, overlay] isGlow in
            dictation.tellsVoicesApart = isGlow
            if isGlow { overlay.glow.prepare() }
        }
        follow({ [dictation] in dictation.hearsSomeoneElse }) { [overlay] _ in overlay.updateGlow() }
        follow({ [dictation] in dictation.state }) { [weak self] state in
            self?.overlay.update()
            if state == .needsModels { self?.welcome.showInFront() }
            if state == .needsVoice || state == .ready, self?.welcome.isVisible == true { self?.welcome.close() }
            if state == .needsVoice { self?.voice.showInFront() }
        }
    }

    func listenForTriggers() {
        // The shortcut keeps working when the trackpad is chosen.
        if !Shortcut.register(pressed) { overlay.notice("\(Shortcut.name) is not available.") }
        TrackpadPress.handle(pressed)
        follow({ [dictation, preferences] in preferences.trigger == .trackpad && dictation.canType }) { TrackpadPress.setEnabled($0) }
    }

    func pressed(_ isDown: Bool) {
        if isDown, dictation.state == .needsVoice { voice.showInFront() }
        if isDown, dictation.state == .needsModels { welcome.showInFront() }
        switch preferences.talking {
        case .tap: if isDown { dictation.toggle() }
        case .hold: isDown ? dictation.hold() : dictation.release()
        }
    }

    /// How far the open menu is from the icon's left edge, and from the menu bar.
    func menuOffset() async throws -> (left: Double, gap: Double) {
        item.button?.performClick(nil)
        try await Task.sleep(for: .seconds(0.5))
        defer { menu.close() }
        let content = menu.frame.insetBy(dx: SoftWindow.margin, dy: SoftWindow.margin), icon = item.button?.window?.frame ?? .zero
        return (content.minX - icon.minX, icon.minY - content.maxY)
    }

    /// Opens the menu and the settings for a moment. Returns whether each showed up, fully on screen.
    func showWindows() async throws -> [Bool] {
        item.button?.performClick(nil)
        try await Task.sleep(for: .seconds(0.5))
        let menuShown = isOnScreen(menu)
        menu.close()
        settings.showInFront()
        try await Task.sleep(for: .seconds(0.5))
        let settingsShown = isOnScreen(settings)
        settings.close()
        return [menuShown, settingsShown]
    }

    private func isOnScreen(_ window: NSWindow) -> Bool {
        let content = window.frame.insetBy(dx: SoftWindow.margin, dy: SoftWindow.margin)
        return window.isVisible && content.width > 100 && NSScreen.screens.contains { $0.frame.contains(content) }
    }

    @objc private func toggleMenu() {
        // Clicking the icon takes focus from an open menu, which has closed it by now.
        guard Date.now.timeIntervalSince(menuClosed) > 0.2, let icon = item.button?.window?.frame else { return }
        menu.delegate = self
        menu.layoutIfNeeded()
        let size = menu.frame.size, margin = SoftWindow.margin
        let edge = (item.button?.window?.screen ?? NSScreen.main)?.visibleFrame.maxX ?? icon.maxX
        // Where macOS puts its own menus, measured on macOS 27.
        menu.setFrameTopLeftPoint(NSPoint(
            x: min(icon.minX - 5, edge - size.width + 2 * margin) - margin, y: icon.minY - 1 + margin))
        menu.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if notification.object as? NSWindow === voice { dictation.cancelVoice() }
    }

    func windowDidResignKey(_ notification: Notification) {
        guard notification.object as? NSWindow === menu else { return }
        menu.close()
        menuClosed = .now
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
