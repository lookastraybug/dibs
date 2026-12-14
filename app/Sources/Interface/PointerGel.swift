import SwiftUI

/// The gel from the app's icon, beside the pointer while the trackpad is pressed. It never takes a click.
final class PointerGel {
    enum Phase { case gone, filling, filled, failed }

    @Observable final class Look { var phase = Phase.gone }

    let look = Look()
    var phase: Phase { look.phase }
    private let panel = NSPanel.overlay()
    private var following: Task<Void, Never>?
    private var leaving: Task<Void, Never>?
    static let size = 56.0

    init(dictation: Dictation, preferences: Preferences) {
        panel.contentView = NSHostingView(rootView: PointerGelView(look: look, dictation: dictation, preferences: preferences))
    }

    func show(_ phase: Phase) {
        guard phase != look.phase else { return }
        leaving?.cancel()
        if phase != .gone, following == nil {
            place()
            panel.orderFrontRegardless()
            following = Task {
                while !Task.isCancelled {
                    place()
                    try? await Task.sleep(for: .milliseconds(16))
                }
            }
        }
        look.phase = phase
        switch phase {
        case .gone:
            leaving = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                following?.cancel()
                following = nil
                panel.orderOut(nil)
            }
        case .failed:
            leaving = Task {
                try? await Task.sleep(for: .seconds(1))
                if !Task.isCancelled { show(.gone) }
            }
        case .filling, .filled: break
        }
    }

    /// Below and to the right, off the text. On the other side at the edge of the screen.
    private func place() {
        let pointer = NSEvent.mouseLocation, size = Self.size
        let screen = NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(pointer) }?.frame ?? .infinite
        let middle = CGPoint(
            x: pointer.x + (pointer.x + 42 > screen.maxX ? -24 : 26), y: pointer.y + (pointer.y - 42 < screen.minY ? 24 : -28))
        panel.setFrame(CGRect(x: middle.x - size / 2, y: middle.y - size / 2, width: size, height: size), display: true)
    }
}

struct PointerGelView: View {
    let look: PointerGel.Look
    let dictation: Dictation
    let preferences: Preferences
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let isGone = look.phase == .gone, level = look.phase == .filled ? dictation.level : 0
        Gel(fill: look.phase == .filling || look.phase == .gone ? 0 : 1, isGrey: look.phase == .failed, fills: look.phase == .filling)
            .frame(width: 22, height: 22)
            .shadow(color: Color(preferences.theme.colors.accent).opacity(0.8 * level), radius: 4 + 6 * level)
            .scaleEffect(still ? 1 : isGone ? 0.4 : 1 + 0.3 * level)
            .opacity(isGone ? 0 : still && look.phase == .filled ? 0.7 + 0.3 * level : 1)
            .animation(.easeOut(duration: 0.15), value: level)
            .animation(.easeOut(duration: still ? 0.15 : 0.22), value: look.phase)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
            .themed(preferences.theme)
    }
}

/// A drop of gel that fills from the bottom.
struct Gel: View {
    let fill: Double
    var isGrey = false
    /// Counts up to a full drop by itself, in the time a long press takes.
    var fills = false
    @State private var risen = false
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let size = space.size.width, accent = Color(theme.colors.accent)
            let dark = accent.mix(with: .black, by: 0.35), light = accent.mix(with: .white, by: 0.75)
            let level = fills ? (risen ? 1 : 0) : fill
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(Color.white.opacity(0.35))
                Circle()
                    .fill(EllipticalGradient(
                        stops: [.init(color: light, location: 0), .init(color: accent, location: 0.5), .init(color: dark, location: 1)],
                        center: .init(x: 0.5, y: 0.95), endRadiusFraction: 0.95))
                    .mask(alignment: .bottom) {
                        if still { Rectangle().opacity(level) } else { Rectangle().frame(height: size * level) }
                    }
                Ellipse()
                    .fill(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                    .frame(width: size * 0.62, height: size * 0.38)
                    .offset(y: -size * 0.24)
                Circle().strokeBorder(dark.opacity(0.7), lineWidth: 0.75)
            }
            .grayscale(isGrey ? 1 : 0)
            .opacity(isGrey ? 0.7 : 1)
        }
        .onChange(of: fills, initial: true) { _, now in
            if !now { return risen = false }
            withAnimation(.linear(duration: (LongPress.delay - LongPress.hint) / .seconds(1))) { risen = true }
        }
    }
}
