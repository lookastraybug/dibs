import SwiftUI

/// The pill, and short messages. One shape that stretches from one into the other.
@Observable
final class Bubble {
    enum Content: Hashable { case nothing, pill, notice(String, label: String?) }
    var content = Content.nothing
    /// What a click does, if anything.
    var action: (() -> Void)?
    var close: () -> Void = {}
    /// Where it is in its panel, from the top left.
    @ObservationIgnored var frame = CGRect.zero
}

struct BubbleView: View {
    let bubble: Bubble
    let dictation: Dictation
    let preferences: Preferences
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var space

    var body: some View {
        GlassEffectContainer {
            if bubble.content != .nothing {
                HStack(spacing: 0) {
                    Button { bubble.action?() } label: {
                        inside
                            .padding(.leading, 20)
                            .padding(.trailing, canClose ? 8 : 20)
                            .padding(.vertical, 12)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(spoken)
                    if canClose {
                        Button { bubble.close() } label: {
                            Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).frame(width: 32, height: 32).contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close")
                        .padding(.trailing, 8)
                    }
                }
                .modifier(BubbleSurface(shape: shape, isLive: isLive, isClickable: bubble.action != nil, level: dictation.level))
                .glassEffectID("pill", in: space)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { bubble.frame = $0 }
                .id(still ? bubble.content : .pill)  // Cross-fades instead of stretching.
                .transition(.opacity)
            }
        }
        .animation(still ? .easeInOut(duration: 0.2) : .smooth(duration: 0.35), value: bubble.content)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.bottom, 40)
        .themed(preferences.theme)
    }

    private var canClose: Bool {
        if case .notice(_, .some) = bubble.content { true } else { false }
    }

    /// What a click does, for VoiceOver.
    private var spoken: String {
        switch bubble.content {
        case .nothing: ""
        case .pill: dictation.state == .listening ? "Stop Dictation" : "Typing"
        case .notice(let text, let label): [text, label].compactMap(\.self).joined(separator: " ")
        }
    }

    private var isLive: Bool { bubble.content == .pill && dictation.state == .listening }

    /// A capsule for one line. With more lines the corners stay the same.
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 22) }

    @ViewBuilder private var inside: some View {
        switch bubble.content {
        case .nothing: EmptyView()
        case .pill:
            PillContent(
                isListening: dictation.state == .listening, level: dictation.level, text: dictation.showsLiveText && dictation.livePlace == .screen ? dictation.liveText : "")
        case .notice(let text, let label):
            HStack(spacing: 12) {
                Text(text).lineLimit(3).frame(maxWidth: 400).fixedSize()
                if let label { Text(label).fontWeight(.semibold).fixedSize() }
            }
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
    var pointer: () -> CGPoint = { NSEvent.mouseLocation }

    init(bubble: Bubble, dictation: Dictation, preferences: Preferences) {
        self.bubble = bubble
        let host = Host(rootView: BubbleView(bubble: bubble, dictation: dictation, preferences: preferences))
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
                self?.followPointer()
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

    private func followPointer() {
        let takesClicks = bubble.action != nil && bubble.content != .nothing && bubbleFrame.contains(pointer())
        if panel.ignoresMouseEvents == takesClicks { panel.ignoresMouseEvents = !takesClicks }
    }
}

private struct BubbleSurface: ViewModifier {
    let shape: RoundedRectangle
    let isLive: Bool, isClickable: Bool
    let level: Double
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    func body(content: Content) -> some View {
        let colors = theme.colors
        switch theme {
        case .native: content.glassEffect(.regular.interactive(isClickable), in: shape)
        case .aqua:
            content
                .foregroundStyle(Color(isLive ? colors.textOnAccent : colors.text))
                .background {
                    Raised(shape: shape, isColored: isLive)
                        .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                        // The light under it follows my voice.
                        .shadow(color: isLive ? Color(colors.accent).opacity(0.45 + (still ? 0 : 0.4 * level)) : .clear, radius: 12, y: 5)
                        .animation(.easeOut(duration: 0.15), value: level)
                }
        case .sky:
            content
                .background {
                    shape.fill(.ultraThinMaterial)
                        .overlay { shape.fill(Color(colors.background).opacity(0.6)) }
                        .overlay {
                            shape.fill(EllipticalGradient(
                                colors: [.white.opacity(0.7), .clear], center: .init(x: 0.3, y: 0), endRadiusFraction: 0.6))
                        }
                        .overlay {
                            shape.fill(EllipticalGradient(
                                colors: [Color(colors.accent).opacity(0.45), .clear], center: .init(x: 0.6, y: 1.1), endRadiusFraction: 0.7))
                        }
                        .overlay { shape.strokeBorder(.white.opacity(0.7)) }
                        .shadow(color: Color(red: 0, green: 0.1, blue: 0.3).opacity(0.35), radius: 14, y: 8)
                }
        }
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
        .opacity(isListening ? 1 : 0.6)
    }
}
