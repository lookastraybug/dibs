import SwiftUI

/// Shows the chosen style above every app while I dictate. It never takes clicks or focus.
final class Overlay {
    private let dictation: Dictation
    private let preferences: Preferences
    private var panels: [NSPanel] = []
    private var following: Task<Void, Never>?
    private var message: NSPanel?
    let glow = EdgeGlow()

    init(dictation: Dictation, preferences: Preferences) {
        self.dictation = dictation
        self.preferences = preferences
    }

    func update() {
        following?.cancel()
        panels.forEach { $0.close() }
        panels = []
        if dictation.state == .listening { message?.close() }
        updateGlow()
        guard dictation.state == .listening || dictation.state == .transcribing else { return }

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

    /// A message that goes away by itself.
    func notice(_ text: String) {
        message?.close()
        guard let area = NSScreen.main?.visibleFrame else { return }
        let panel = show(Notice(text: text), in: CGRect(x: area.midX - 320, y: area.minY, width: 640, height: 120))
        panels.removeAll { $0 === panel }
        message = panel
        NSAccessibility.post(element: NSApp as Any, notification: .announcementRequested, userInfo: [
            .announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
        Task {
            try? await Task.sleep(for: .seconds(4))
            panel.close()
        }
    }

    private func showPill() {
        guard let area = NSScreen.main?.visibleFrame else { return }
        show(LivePill(dictation: dictation), in: CGRect(x: area.midX - 320, y: area.minY, width: 640, height: 140))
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
        panel.contentView = NSHostingView(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity))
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

private struct LivePill: View {
    let dictation: Dictation

    var body: some View {
        Pill(isListening: dictation.state == .listening, level: dictation.level, text: dictation.showsLiveText ? dictation.liveText : "")
    }
}

struct Pill: View {
    let isListening: Bool
    let level: Double
    var text = ""
    private static let shape = [0.5, 0.8, 1, 0.8, 0.5]

    /// The end of what I am saying, up to about two lines.
    private var words: String? {
        guard text.count > 120 else { return text.isEmpty ? nil : text }
        return "…" + text.suffix(120).drop { $0 != " " }.dropFirst()
    }

    var body: some View {
        HStack(spacing: 12) {
            HStack(spacing: 3) {
                ForEach(Self.shape.indices, id: \.self) { bar in
                    Capsule().frame(width: 3, height: 4 + (isListening ? 14 * level * Self.shape[bar] : 0))
                }
            }
            .frame(height: 18)
            .foregroundStyle(isListening ? Theme.blue : Theme.grey)
            .animation(.easeOut(duration: 0.12), value: level)
            Text(words ?? (isListening ? "Listening" : "Typing"))
                .foregroundStyle(isListening ? Theme.strongText : Theme.quietText)
                .frame(maxWidth: 480)
                .fixedSize(horizontal: words == nil, vertical: true)
        }
        .font(.system(size: 14))
        .padding(.horizontal, 20)
        .padding(.vertical, 11)
        .pillow(Theme.panel, in: .rect(cornerRadius: 20), shadow: .black.opacity(0.18), radius: 9, y: 5)
    }
}

struct Notice: View {
    let text: String

    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(Theme.amber).frame(width: 10, height: 10)
            Text(text).lineLimit(2)
        }
        .font(.system(size: 14))
        .foregroundStyle(Theme.strongText)
        .padding(.horizontal, 20)
        .padding(.vertical, 11)
        .pillow(Theme.panel, shadow: .black.opacity(0.18), radius: 9, y: 5)
    }
}

struct PulsingCaret: View {
    let dictation: Dictation
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let listening = dictation.state == .listening
            Capsule()
                .fill(listening ? Theme.blue : Theme.grey)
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
        let color = dictation.state == .listening ? Theme.blue : Theme.grey
        Circle().fill(color)
            .overlay { Circle().fill(.white).padding(3) }
            .overlay { Circle().fill(color).padding(6) }
    }
}
