import SwiftUI
import os

/// Shows the chosen style above every app while I dictate. It never takes focus.
final class Overlay {
    private let dictation: Dictation
    private let preferences: Preferences
    private var panels: [NSPanel] = []
    private var following: Task<Void, Never>?
    private(set) lazy var bubble = {
        let bubble = Bubble()
        bubble.close = { [weak self] in self?.put(.nothing) }
        return bubble
    }()
    /// The bubble's next step: going away, or closing once it has faded.
    private var leaving: Task<Void, Never>?
    private(set) lazy var bubblePanel = BubblePanel(bubble: bubble, dictation: dictation, preferences: preferences)
    let glow = EdgeGlow()
    private(set) lazy var gel = PointerGel(dictation: dictation, preferences: preferences)
    private let log = Logger(subsystem: "com.lookastraybug.dibs", category: "overlay")

    init(dictation: Dictation, preferences: Preferences) {
        self.dictation = dictation
        self.preferences = preferences
    }

    func update() {
        updateGel()
        following?.cancel()
        panels.forEach { $0.close() }
        panels = []
        updateGlow()
        guard dictation.state == .listening || dictation.state == .transcribing else {
            if bubble.content == .pill { put(.nothing) }
            return
        }
        // Live words that cannot go into the text box are shown here instead.
        let showsWords = dictation.showsLiveText && dictation.livePlace == .screen
        if preferences.display == .pill || showsWords { showPill() } else if dictation.state == .listening { put(.nothing) }
    }

    /// Blue while I talk, faint grey while someone else does or while it types.
    func updateGlow() {
        switch dictation.state {
        case _ where preferences.display != .glow: glow.show(.off)
        case .listening: glow.show(dictation.hearsSomeoneElse ? .quiet : .me)
        case .transcribing: glow.show(.quiet)
        default: glow.show(.off)
        }
    }

    /// A message that asks for something stays until it is clicked, closed, or I dictate again. Others go away by themselves.
    func notice(_ text: String, label: String? = nil, action: (() -> Void)? = nil) {
        put(.notice(text, label: label), action: action.map { act in { [weak self] in
            self?.put(.nothing)
            act()
        } })
        if preferences.trigger == .trackpad { gel.show(.failed) }
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: [text, label].compactMap(\.self).joined(separator: " "), .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
        guard action == nil else { return }
        leaving = Task {
            try? await Task.sleep(for: .seconds(4))
            if !Task.isCancelled { put(.nothing) }
        }
    }

    /// A click on the pill stops the dictation.
    private func showPill() { put(.pill, action: { [dictation] in if dictation.state == .listening { dictation.toggle() } }) }

    private func put(_ content: Bubble.Content, action: (() -> Void)? = nil) {
        leaving?.cancel()
        leaving = nil
        bubble.action = action
        guard content != bubble.content else { return }
        if content != .nothing { bubblePanel.show() }
        bubble.content = content
        if content == .nothing {
            leaving = Task {
                try? await Task.sleep(for: .seconds(0.5))
                if !Task.isCancelled { bubblePanel.hide() }
            }
        }
    }

    /// The gel beside the pointer, for a long press: it fills up, then follows my voice.
    private func updateGel() {
        guard preferences.trigger == .trackpad else { return gel.show(.gone) }
        switch dictation.state {
        case .startingMicrophone: gel.show(.filled)
        case .listening: gel.show(.filled)
        default: if gel.phase == .filled { gel.show(.gone) }
        }
    }

    func hint(_ isWaiting: Bool) {
        if isWaiting, dictation.state == .ready || dictation.state == .listening { gel.show(.filling) } else if gel.phase == .filling { gel.show(.gone) }
    }

    @discardableResult
    private func show(_ view: some View, in frame: CGRect) -> NSPanel {
        let panel = NSPanel.overlay()
        panel.contentView = NSHostingView(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity).themed(preferences.theme))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        panels.append(panel)
        return panel
    }
}

extension NSPanel {
    /// Above every app, and never in the way of a click.
    static func overlay() -> NSPanel {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        return panel
    }
}
