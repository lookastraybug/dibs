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
        let pointer = NSEvent.mouseLocation, size = Self.size
        let screen = NSScreen.screens.first { $0.frame.insetBy(dx: -1, dy: -1).contains(pointer) }?.frame ?? .infinite
        let middle = CGPoint(
            x: pointer.x + (pointer.x + 46 > screen.maxX ? -26 : 28), y: pointer.y + (pointer.y - 46 < screen.minY ? 26 : -30))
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

/// The mark beside the pointer, in the look of the theme. `fill` is how far the press has come, `level` my voice.
struct PointerMark: View {
    let fill: Double
    var level = 0.0
    var isGrey = false
    @Environment(\.theme) private var theme
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let accent = Color(theme.colors.accent)
        Group {
            switch theme {
            case .native: glass(accent)
            case .aqua: Gel(fill: fill).frame(width: 22, height: 22).shadow(color: accent.opacity(0.8 * level), radius: 4 + 6 * level)
            case .sky: sky(accent)
            }
        }
        .grayscale(isGrey ? 1 : 0)
        .opacity(isGrey ? 0.7 : still && fill == 1 ? 0.7 + 0.3 * level : 1)
        .scaleEffect(still ? 1 : 1 + 0.25 * level)
        .animation(.easeOut(duration: 0.15), value: level)
    }

    /// Liquid Glass, with a ring that fills while I press and the menu bar mark inside.
    private func glass(_ accent: Color) -> some View {
        ZStack {
            ring(accent).padding(3)
            if let mark = NSImage(named: "DibsMenuReadyTemplate") {
                Image(nsImage: mark).renderingMode(.template).resizable().interpolation(.high).frame(width: 19, height: 19).foregroundStyle(fill == 1 ? accent : .primary)
            }
        }
        .frame(width: 30, height: 30)
        .glassEffect(.regular, in: .circle)
    }

    /// Frosted, with a white rim and the gel inside.
    private func sky(_ accent: Color) -> some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().fill(EllipticalGradient(colors: [.white.opacity(0.7), .clear], center: .init(x: 0.3, y: 0), endRadiusFraction: 0.7))
            ring(accent).padding(2.5)
            Gel(fill: 1).frame(width: 17, height: 17).opacity(fill == 1 ? 1 : 0.35)
            Circle().strokeBorder(.white.opacity(0.8))
        }
        .frame(width: 28, height: 28)
        .shadow(color: Color(red: 0, green: 0.1, blue: 0.3).opacity(0.3), radius: 4, y: 2)
    }

    @ViewBuilder private func ring(_ accent: Color) -> some View {
        if still {
            Circle().stroke(accent, lineWidth: 2).opacity(fill)
        } else {
            Circle().trim(from: 0, to: fill).stroke(accent, style: StrokeStyle(lineWidth: 2, lineCap: .round)).rotationEffect(.degrees(-90))
        }
    }
}

/// The app's icon, in the look of the theme: Liquid Glass with the mark in Native, the gel in Aqua Gel, frosted in Sky Glass.
struct DibsIcon: View {
    let size: Double
    @Environment(\.theme) private var theme

    var body: some View {
        let accent = Color(theme.colors.accent)
        switch theme {
        case .aqua:
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: size, height: size)
        case .native:
            Group {
                if let mark = NSImage(named: "DibsMenuReadyTemplate") {
                    Image(nsImage: mark).renderingMode(.template).resizable().interpolation(.high).foregroundStyle(accent)
                        .frame(width: size * 0.5, height: size * 0.5)
                }
            }
            .frame(width: size * 0.8, height: size * 0.8)
            .glassEffect(.regular, in: .circle)
            .frame(width: size, height: size)
        case .sky:
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(EllipticalGradient(colors: [.white.opacity(0.7), .clear], center: .init(x: 0.3, y: 0), endRadiusFraction: 0.7))
                Gel(fill: 1).frame(width: size * 0.42, height: size * 0.42)
                Circle().strokeBorder(.white.opacity(0.8))
            }
            .frame(width: size * 0.8, height: size * 0.8)
            .shadow(color: Color(red: 0, green: 0.1, blue: 0.3).opacity(0.3), radius: 6, y: 3)
            .frame(width: size, height: size)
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
