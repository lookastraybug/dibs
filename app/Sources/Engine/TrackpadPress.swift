import AppKit
import os

/// One deep press, from the second click until the finger lifts. Easing off a little does not end it.
struct PressTracker {
    enum Change { case began, ended }
    private(set) var isHeld = false

    /// Stage 0 is lifted, 1 is a normal click, 2 is a deep press.
    mutating func pressure(stage: Int) -> Change? {
        if stage >= 2, !isHeld { isHeld = true; return .began }
        return stage == 0 ? lifted() : nil
    }

    mutating func lifted() -> Change? {
        guard isHeld else { return nil }
        isHeld = false
        return .ended
    }
}

/// Watches for deep presses in any app, the way a push to talk button would. Needs the same permission as typing.
///
/// The click that starts a press has already reached the app by then, since holding every click back would slow the
/// whole Mac down. After that, dragging and Look Up are kept from the app until the finger lifts.
enum TrackpadPress {
    private static let log = Logger(subsystem: "com.lookastraybug.speaker-lock", category: "trackpad")
    private static let pressure = CGEventType(rawValue: UInt32(NSEvent.EventType.pressure.rawValue))!
    private static var presses: CFMachPort?
    /// On only during a press, so ordinary dragging never passes through this app.
    private static var drags: CFMachPort?
    private static var tracker = PressTracker()
    private static var onChange: (PressTracker.Change) -> Void = { _ in }

    static func handle(_ onChange: @escaping (PressTracker.Change) -> Void) { self.onChange = onChange }

    static func setEnabled(_ enabled: Bool) {
        if enabled, presses == nil {
            presses = tap(for: [pressure])
            drags = tap(for: [.leftMouseDragged, .leftMouseUp])
            log.notice("watching: \(presses != nil && drags != nil)")
        }
        if let presses { CGEvent.tapEnable(tap: presses, enable: enabled) }
        if !enabled { report(tracker.lifted()) }
        if let drags { CGEvent.tapEnable(tap: drags, enable: false) }
    }

    private static func tap(for types: [CGEventType]) -> CFMachPort? {
        let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
            eventsOfInterest: types.reduce(0) { $0 | 1 << CGEventMask($1.rawValue) },
            callback: { _, type, event, _ in
                // The tap sits on the main run loop.
                nonisolated(unsafe) let event = event
                let passes = MainActor.assumeIsolated { TrackpadPress.received(type, event) }
                return passes ? Unmanaged.passUnretained(event) : nil
            }, userInfo: nil)
        guard let port else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        return port
    }

    /// Returns whether the app under the pointer gets the event too.
    private static func received(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case pressure:
            let stage = NSEvent(cgEvent: event)?.stage ?? 0
            report(tracker.pressure(stage: stage))
            return stage < 2
        case .leftMouseDragged:
            return !tracker.isHeld
        case .leftMouseUp:
            report(tracker.lifted())
            return true
        default:
            // macOS turns a tap off when it was slow. A lift may have been missed, so end the press.
            report(tracker.lifted())
            if let presses { CGEvent.tapEnable(tap: presses, enable: true) }
            return true
        }
    }

    private static func report(_ change: PressTracker.Change?) {
        guard let change else { return }
        log.notice("press \(change == .began ? "began" : "ended")")
        if let drags { CGEvent.tapEnable(tap: drags, enable: change == .began) }
        onChange(change)
    }
}
