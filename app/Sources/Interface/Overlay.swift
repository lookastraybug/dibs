import SwiftUI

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

    init(dictation: Dictation, preferences: Preferences) {
        self.dictation = dictation
        self.preferences = preferences
    }

    func update() {
        following?.cancel()
        panels.forEach { $0.close() }
        panels = []
        updateGlow()
        guard dictation.state == .listening || dictation.state == .transcribing else {
            if bubble.content == .pill { put(.nothing) }
            return
        }
        if dictation.state == .listening, preferences.display != .pill, !dictation.showsLiveText { put(.nothing) }

        switch preferences.display {
        case .pill: if !dictation.showsLiveText { showPill() }
        case .caret: showCaret()
        case .glow, .icon: break
        }
        if dictation.showsLiveText { showPill() }
        if preferences.trigger == .trackpad { showRing() }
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

    private func showCaret() {
        guard let caret = Caret.frame() else { return showPill() }
        let frame = { (caret: CGRect) in caret.insetBy(dx: -8, dy: -caret.height / 2) }
        let panel = show(PulsingCaret(dictation: dictation), in: frame(caret))
        following = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(500))
                if !Task.isCancelled, let caret = Caret.frame() { panel.setFrame(frame(caret), display: true) }
            }
        }
    }

    private func showRing() {
        let frame = { CGRect(x: NSEvent.mouseLocation.x + 14, y: NSEvent.mouseLocation.y - 36, width: 18, height: 18) }
        let panel = show(PressRing(dictation: dictation), in: frame())
        let caretFollowing = following
        following = Task {
            await withTaskCancellationHandler {
                while !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(16))
                    panel.setFrameOrigin(frame().origin)
                }
            } onCancel: { caretFollowing?.cancel() }
        }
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

struct PulsingCaret: View {
    let dictation: Dictation
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let listening = dictation.state == .listening
            Capsule()
                .fill(listening ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: 3, height: space.size.height / 2)
                .phaseAnimator(listening && !still ? [false, true] : [false]) { caret, tall in
                    caret.scaleEffect(y: tall ? 1.7 : 1).opacity(tall ? 0.45 : 1)
                } animation: { _ in .easeInOut(duration: 0.45) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct PressRing: View {
    let dictation: Dictation

    var body: some View {
        let color = dictation.state == .listening ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary)
        Circle().fill(color)
            .overlay { Circle().fill(.background).padding(3) }
            .overlay { Circle().fill(color).padding(6) }
    }
}
