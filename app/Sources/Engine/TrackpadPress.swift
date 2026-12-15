import AppKit
import os

/// Tells a long press from a click or a drag.
struct LongPress {
    static let delay = Duration.milliseconds(400)
    /// Ordinary clicks are shorter than this.
    static let hint = Duration.milliseconds(150)
    private var start: CGPoint?
    private(set) var isHeld = false

    mutating func down(at point: CGPoint) { start = point }

    func isStill(at point: CGPoint) -> Bool { start.map { hypot(point.x - $0.x, point.y - $0.y) < 4 } ?? false }

    /// Call once `delay` has passed. Returns whether the finger is still down and has not moved.
    mutating func waited(at point: CGPoint) -> Bool {
        guard !isHeld, isStill(at: point) else { return false }
        isHeld = true
        return true
    }

    /// Returns whether a long press just ended.
    mutating func up() -> Bool {
        defer { self = LongPress() }
        return isHeld
    }
}

/// Watches for long presses in any app. Needs the same permission as typing.
///
/// macOS does not pass on how hard the trackpad is pressed, so this uses how long. The click that starts a press has
/// already reached the app in front, since holding every click back would slow the whole Mac down. After that, dragging
/// is kept from the app until the finger lifts.
enum TrackpadPress {
    private static let log = Logger(subsystem: "com.lookastraybug.dibs", category: "trackpad")
    private static var clicks: CFMachPort?
    /// On only during a long press, so ordinary dragging never passes through this app.
    private static var drags: CFMachPort?
    private static var press = LongPress()
    private static var waiting: Task<Void, Never>?
    private static var onChange: (_ isDown: Bool) -> Void = { _ in }
    /// True when a press may become a long one, false when it did not.
    static var onHint: (_ isWaiting: Bool) -> Void = { _ in }
    /// Whether a press at this point may start talking. Asked before the mark shows.
    static var accepts: (_ point: CGPoint) async -> Bool = { _ in true }
    private static var isHinting = false { didSet { if isHinting != oldValue { onHint(isHinting) } } }

    static func handle(_ onChange: @escaping (_ isDown: Bool) -> Void) { self.onChange = onChange }

    /// Turning it off lets go of the taps, since ones made before the permission came back stay deaf.
    static func setEnabled(_ enabled: Bool) {
        lift()
        for port in [clicks, drags].compactMap(\.self) {
            CGEvent.tapEnable(tap: port, enable: false)
            CFMachPortInvalidate(port)
        }
        (clicks, drags) = (nil, nil)
        guard enabled else { return log.notice("watching: off") }
        clicks = tap(for: [.leftMouseDown, .leftMouseUp])
        drags = tap(for: [.leftMouseDragged])
        if let drags { CGEvent.tapEnable(tap: drags, enable: false) }
        log.notice("watching: \(clicks != nil && drags != nil)")
    }

    private static func tap(for types: [CGEventType]) -> CFMachPort? {
        let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: types.reduce(0) { $0 | 1 << CGEventMask($1.rawValue) },
            callback: { _, type, event, _ in
                // The tap sits on the main run loop.
                let passes = MainActor.assumeIsolated { TrackpadPress.received(type) }
                return passes ? Unmanaged.passUnretained(event) : nil
            }, userInfo: nil)
        guard let port else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        return port
    }

    /// Returns whether the app under the pointer gets the event too.
    private static func received(_ type: CGEventType) -> Bool {
        switch type {
        case .leftMouseDown:
            let point = NSEvent.mouseLocation
            press.down(at: point)
            waiting?.cancel()
            // Browsers and Electron apps describe their pages only once asked.
            if let app = NSWorkspace.shared.frontmostApplication?.processIdentifier { TextBox.wake(app) }
            waiting = Task {
                let isAccepted = Task { await accepts(point) }  // Asked while the press is still too short to count.
                try? await Task.sleep(for: LongPress.hint)
                guard !Task.isCancelled, press.isStill(at: NSEvent.mouseLocation) else { return }
                guard await isAccepted.value else { return log.notice("not a place to type") }
                guard !Task.isCancelled else { return }
                isHinting = true
                try? await Task.sleep(for: LongPress.delay - LongPress.hint)
                guard !Task.isCancelled else { return }
                guard press.waited(at: NSEvent.mouseLocation) else { return isHinting = false }
                log.notice("long press")
                if let drags { CGEvent.tapEnable(tap: drags, enable: true) }
                onChange(true)
            }
        case .leftMouseDragged:
            return !press.isHeld
        case .leftMouseUp:
            lift()
        case .tapDisabledByTimeout:
            // macOS turns a tap off when it was slow. A lift may have been missed, so end the press.
            lift()
            if let clicks { CGEvent.tapEnable(tap: clicks, enable: true) }
        default:
            break  // Turning a tap off ourselves is also reported here. Reacting to that would go round forever.
        }
        return true
    }

    private static func lift() {
        waiting?.cancel()
        if let drags { CGEvent.tapEnable(tap: drags, enable: false) }
        defer { isHinting = false }
        if press.up() {
            log.notice("lifted")
            onChange(false)
        }
    }
}
