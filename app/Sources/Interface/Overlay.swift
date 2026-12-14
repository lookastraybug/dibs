import SwiftUI

/// Shows the chosen style above every app while I dictate. It never takes clicks or focus.
final class Overlay {
    private let dictation: Dictation
    private var panels: [NSPanel] = []
    private var following: Task<Void, Never>?

    init(dictation: Dictation) { self.dictation = dictation }

    func update() {
        following?.cancel()
        panels.forEach { $0.close() }
        panels = []
        guard dictation.state == .listening || dictation.state == .transcribing else { return }

        switch Display.current {
        case .pill: showPill()
        case .caret: showCaret()
        case .glow: if let screen = NSScreen.main { show(EdgeGlow(dictation: dictation), in: screen.frame) }
        case .icon, .nothing: break
        }
        if Trigger.current == .trackpad, Display.current != .nothing { showRing() }
    }

    private func showPill() {
        guard let area = NSScreen.main?.visibleFrame else { return }
        show(Pill(dictation: dictation), in: CGRect(x: area.midX - 120, y: area.minY + 12, width: 240, height: 80))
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
        let panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = NSHostingView(rootView: view.frame(maxWidth: .infinity, maxHeight: .infinity))
        panel.setFrame(frame, display: true)
        panel.orderFrontRegardless()
        panels.append(panel)
        return panel
    }
}

struct Pill: View {
    let dictation: Dictation
    private static let shape = [0.5, 0.8, 1, 0.8, 0.5]

    var body: some View {
        let listening = dictation.state == .listening
        HStack(spacing: 12) {
            HStack(spacing: 3) {
                ForEach(Self.shape.indices, id: \.self) { bar in
                    Capsule().frame(width: 3, height: 4 + (listening ? 14 * dictation.level * Self.shape[bar] : 0))
                }
            }
            .frame(height: 18)
            .animation(.easeOut(duration: 0.12), value: dictation.level)
            Text(listening ? "Listening" : "Typing")
        }
        .font(.system(size: 13))
        .foregroundStyle(Color(white: listening ? 0.96 : 0.6))
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Color(white: 0.115).opacity(0.9), in: .capsule)
        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }
}

struct PulsingCaret: View {
    let dictation: Dictation
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let listening = dictation.state == .listening
            Capsule()
                .fill(listening ? Color.accentColor : .secondary)
                .frame(width: 3, height: space.size.height / 2)
                .phaseAnimator(listening && !still ? [false, true] : [false]) { caret, tall in
                    caret.scaleEffect(y: tall ? 1.7 : 1).opacity(tall ? 0.45 : 1)
                } animation: { _ in .easeInOut(duration: 0.45) }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct EdgeGlow: View {
    let dictation: Dictation
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let listening = dictation.state == .listening
        ZStack {
            Rectangle().strokeBorder(Color.accentColor.opacity(0.35), lineWidth: 24).blur(radius: 16)
            Rectangle().strokeBorder(Color.accentColor.opacity(0.9), lineWidth: 3)
        }
        .saturation(listening ? 1 : 0)
        .phaseAnimator(listening && !still ? [1, 0.55] : [listening ? 1 : 0.4]) { glow, opacity in
            glow.opacity(opacity)
        } animation: { _ in .easeInOut(duration: 0.8) }
        .clipped()
    }
}

struct PressRing: View {
    let dictation: Dictation

    var body: some View {
        let color = dictation.state == .listening ? Color.accentColor : .gray
        Circle().fill(color)
            .overlay { Circle().fill(.white).padding(3) }
            .overlay { Circle().fill(color).padding(6) }
    }
}
