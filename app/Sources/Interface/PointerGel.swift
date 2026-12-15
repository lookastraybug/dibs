import SwiftUI

/// The gel from the app's icon, beside the pointer while the trackpad is pressed. It never takes a click.
final class PointerGel: NSObject {
    enum Phase { case gone, filling, filled, failed }

    @Observable final class Look { var phase = Phase.gone }

    let look = Look()
    var phase: Phase { look.phase }
    private let panel = NSPanel.overlay()
    private var following: [Any] = []
    private var leaving: Task<Void, Never>?
    /// Room for the mark at its largest, and its shadow.
    static let size = 96.0

    init(dictation: Dictation, preferences: Preferences) {
        super.init()
        panel.contentView = NSHostingView(rootView: PointerGelView(look: look, dictation: dictation, preferences: preferences))
    }

    func show(_ phase: Phase) {
        guard phase != look.phase else { return }
        leaving?.cancel()
        if phase != .gone, following.isEmpty { follow() }
        look.phase = phase
        switch phase {
        case .gone:
            leaving = Task {
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                stopFollowing()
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

    /// Moves with every move of the pointer, also while the trackpad is held down, and with each frame of the screen as well.
    private func follow() {
        place()
        panel.orderFrontRegardless()
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged]
        let global = NSEvent.addGlobalMonitorForEvents(matching: moves) { [weak self] _ in MainActor.assumeIsolated { self?.place() } }
        let local = NSEvent.addLocalMonitorForEvents(matching: moves) { [weak self] event in
            MainActor.assumeIsolated { self?.place() }
            return event
        }
        let frames = (NSScreen.main ?? NSScreen.screens.first)?.displayLink(target: self, selector: #selector(frame))
        frames?.add(to: .main, forMode: .common)
        following = [global, local, frames].compactMap(\.self)
    }

    private func stopFollowing() {
        for watcher in following {
            if let link = watcher as? CADisplayLink { link.invalidate() } else { NSEvent.removeMonitor(watcher) }
        }
        following = []
    }

    @objc private func frame() { place() }

    /// Below and to the right, off the text. On the other side at the edge of the screen.
    private func place() {
        let pointer = NSEvent.mouseLocation, size = Self.size, mark = PointerMark.size / 32  // The gaps were made for 32 pt.
        let screen = NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(pointer) }?.frame ?? .infinite
        let middle = CGPoint(
            x: pointer.x + (pointer.x + 46 * mark > screen.maxX ? -26 : 28) * mark,
            y: pointer.y + (pointer.y - 46 * mark < screen.minY ? 26 : -30) * mark)
        let frame = CGRect(x: middle.x - size / 2, y: middle.y - size / 2, width: size, height: size)
        guard frame != panel.frame else { return }
        panel.setFrame(CGRect(x: middle.x - size / 2, y: middle.y - size / 2, width: size, height: size), display: true)
    }
}

struct PointerGelView: View {
    let look: PointerGel.Look
    let dictation: Dictation
    let preferences: Preferences
    @State private var risen = false
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let phase = look.phase, isGone = phase == .gone
        PointerMark(
            fill: phase == .filling ? (risen ? 1 : 0) : isGone ? 0 : 1, level: phase == .filled ? dictation.level : 0, isGrey: phase == .failed)
            .scaleEffect(still ? 1 : isGone ? 0.4 : 1)
            .opacity(isGone ? 0 : 1)
            .animation(.easeOut(duration: still ? 0.15 : 0.22), value: phase)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityHidden(true)
            .themed(preferences.theme)
            .onChange(of: phase == .filling, initial: true) { _, isFilling in
                if !isFilling { return risen = false }
                withAnimation(.linear(duration: (LongPress.delay - LongPress.hint) / .seconds(1))) { risen = true }
            }
    }
}

/// The Dibs mark beside the pointer, as it looks in the theme, in a soft glow. `fill` is how far the press has come, and
/// the glow grows with it. While I talk, `level` is my voice and the glow breathes with it.
struct PointerMark: View {
    /// How wide the orb is. The glow and the gap to the pointer follow it.
    static let size = 24.0
    let fill: Double
    var level = 0.0
    var isGrey = false
    @State private var breath = 0.0
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    private var glow: Color {
        let accent = Color(theme.colors.accent)
        return switch theme {
        case .native: accent
        case .aqua: accent.mix(with: .cyan, by: 0.15)
        case .sky: accent.mix(with: .white, by: 0.35)
        }
    }

    var body: some View {
        let isListening = fill >= 1 && !isGrey
        // How strong the glow is: it grows with the press, then follows my voice.
        let strength = isGrey ? 0.15 : isListening ? 0.5 + 0.15 * breath + 0.35 * level : 0.15 + 0.6 * fill
        ZStack {
            Circle()
                .fill(glow)
                .frame(width: Self.size * 0.94, height: Self.size * 0.94)
                .scaleEffect(still ? 1.3 : 0.9 + 0.9 * strength)
                .blur(radius: (6 + 8 * strength) * Self.size / 32)
                .opacity(min(1, 1.3 * strength))
            Mark(size: Self.size)
                .scaleEffect(still ? 1 : 1 + 0.08 * level)
        }
        .frame(width: Self.size * 2.5, height: Self.size * 2.5)  // Room for the glow at its largest, so it is never cut off.
        .saturation(isGrey ? 0 : 1)
        .opacity(isGrey ? 0.7 : 1)
        .animation(.easeOut(duration: 0.12), value: level)
        .animation(.easeOut(duration: 0.25), value: isGrey)
        .onChange(of: isListening, initial: true) { _, isListening in
            guard isListening, !still else { return breath = 0 }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { breath = 1 }
        }
    }
}

/// The Dibs mark on nothing: the orb from the app's icon, drawn again for each theme. No tile behind it.
struct Mark: View {
    /// How wide the orb is. The picture is larger, with room for the orb's shadow.
    let size: Double
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let picture = NSImage(named: "DibsMark-\(theme.rawValue)-\(scheme == .dark ? "dark" : "light")-256") {
            Image(nsImage: picture).resizable().interpolation(.high)
                .frame(width: size / 0.78125, height: size / 0.78125)
                .offset(y: size * 0.03)  // The orb sits a little high in its picture. This puts it in the middle.
                .frame(width: size, height: size)
        } else {
            Gel(fill: 1).frame(width: size, height: size)
        }
    }
}

/// A drop of gel that fills from the bottom.
struct Gel: View {
    let fill: Double
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        GeometryReader { space in
            let size = space.size.width, accent = Color(theme.colors.accent)
            let dark = accent.mix(with: .black, by: 0.35), light = accent.mix(with: .white, by: 0.75)
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(Color.white.opacity(0.35))
                Circle()
                    .fill(EllipticalGradient(
                        stops: [.init(color: light, location: 0), .init(color: accent, location: 0.5), .init(color: dark, location: 1)],
                        center: .init(x: 0.5, y: 0.95), endRadiusFraction: 0.95))
                    .mask(alignment: .bottom) {
                        if still { Rectangle().opacity(fill) } else { Rectangle().frame(height: size * fill) }
                    }
                Ellipse()
                    .fill(LinearGradient(colors: [.white.opacity(0.95), .white.opacity(0.1)], startPoint: .top, endPoint: .bottom))
                    .frame(width: size * 0.62, height: size * 0.38)
                    .offset(y: -size * 0.24)
                Circle().strokeBorder(dark.opacity(0.7), lineWidth: 0.75)
            }
        }
    }
}
