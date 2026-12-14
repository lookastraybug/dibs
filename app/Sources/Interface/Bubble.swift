import SwiftUI

/// The pill, and short messages. One shape that stretches from one into the other.
@Observable
final class Bubble {
    enum Content: Hashable { case nothing, pill, notice(String) }
    var content = Content.nothing
    /// What a click does, if anything.
    var action: (() -> Void)?
    /// Where it is in its panel, from the top left.
    @ObservationIgnored var frame = CGRect.zero
}

struct BubbleView: View {
    let bubble: Bubble
    let dictation: Dictation
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var space

    var body: some View {
        GlassEffectContainer {
            if bubble.content != .nothing {
                Button { bubble.action?() } label: {
                    inside
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .contentShape(shape)
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(bubble.action != nil), in: shape)
                .glassEffectID("pill", in: space)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bubble.frame = $0 }
                .id(still ? bubble.content : .pill)  // Cross-fades instead of stretching.
                .transition(.opacity)
            }
        }
        .animation(still ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35), value: bubble.content)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 40)
    }

    /// A capsule for one line. With more lines the corners stay the same.
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 22) }

    @ViewBuilder private var inside: some View {
        switch bubble.content {
        case .nothing: EmptyView()
        case .pill:
            PillContent(
                isListening: dictation.state == .listening, level: dictation.level, text: dictation.showsLiveText ? dictation.liveText : "")
        case .notice(let text): Text(text).lineLimit(2).frame(maxWidth: 480).fixedSize()
        }
    }
}

/// Holds the bubble above every app. Only the bubble itself takes clicks, and they never take focus from the app in front.
final class BubblePanel {
    private final class Host: NSHostingView<BubbleView> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    let bubble: Bubble
    let panel = NSPanel.overlay()
    private var watching: Task<Void, Never>?

    init(bubble: Bubble, dictation: Dictation) {
        self.bubble = bubble
        let host = Host(rootView: BubbleView(bubble: bubble, dictation: dictation))
        host.sizingOptions = []  // Or long text stretches the panel.
        panel.contentView = host
    }

    func show() {
        guard let area = NSScreen.main?.visibleFrame else { return }
        panel.setFrame(CGRect(x: area.midX - 320, y: area.minY, width: 640, height: 160), display: true)
        panel.orderFrontRegardless()
        // A panel takes clicks everywhere or nowhere, so switch as the pointer moves over the bubble.
        watching = watching ?? Task { [weak self] in
            while !Task.isCancelled {
                self?.follow(NSEvent.mouseLocation)
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
    }

    func hide() {
        watching?.cancel()
        watching = nil
        panel.ignoresMouseEvents = true
        panel.orderOut(nil)
    }

    /// The bubble's place on the screen.
    var bubbleFrame: CGRect {
        CGRect(
            x: panel.frame.minX + bubble.frame.minX, y: panel.frame.maxY - bubble.frame.maxY,
            width: bubble.frame.width, height: bubble.frame.height)
    }

    private func follow(_ pointer: CGPoint) {
        let takesClicks = bubble.action != nil && bubble.content != .nothing && bubbleFrame.contains(pointer)
        if panel.ignoresMouseEvents == takesClicks { panel.ignoresMouseEvents = !takesClicks }
    }
}

struct PillContent: View {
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
            .drawingGroup()  // Glass fades plain shapes, but not pictures.
            .animation(.easeOut(duration: 0.12), value: level)
            Text(words ?? (isListening ? "Listening" : "Typing"))
                .frame(maxWidth: 480)
                .fixedSize(horizontal: words == nil, vertical: true)
        }
        .foregroundStyle(isListening ? Color.primary : .secondary)
    }
}
