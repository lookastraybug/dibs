import AppKit
import SwiftUI
import Testing
@testable import SpeakerLock

@Test(arguments: ["", "hello", "so this is a much longer sentence than one event can carry", "👩‍👩‍👧‍👦 family 👩‍👩‍👧‍👦 café"])
func typedPiecesKeepEveryCharacter(text: String) {
    let pieces = Typing.pieces(of: text)
    #expect(pieces.joined() == text)
    #expect(pieces.allSatisfy { $0.utf16.count <= 20 })
}

@Test func typedEventsCarryTheTextAndNoModifiers() {
    let events = Typing.events(for: "café 👍")
    #expect(events.count == 2)
    for event in events {
        var length = 0
        var units = [UniChar](repeating: 0, count: 20)
        event.keyboardGetUnicodeString(maxStringLength: 20, actualStringLength: &length, unicodeString: &units)
        #expect(String(utf16CodeUnits: units, count: length) == "café 👍")
        #expect(event.flags.isDisjoint(with: [.maskAlternate, .maskCommand, .maskControl, .maskShift]))
    }
}

@Test func aDeepPressLastsUntilTheFingerLifts() {
    var press = PressTracker()
    #expect(press.pressure(stage: 1) == nil)
    #expect(press.pressure(stage: 2) == .began)
    #expect(press.pressure(stage: 2) == nil)
    #expect(press.pressure(stage: 1) == nil)
    #expect(press.isHeld)
    #expect(press.lifted() == .ended)
    #expect(press.pressure(stage: 0) == nil)
}

@Test func aNormalClickIsNotAPress() {
    var press = PressTracker()
    #expect(press.pressure(stage: 1) == nil)
    #expect(press.lifted() == nil)
}

/// Draws each screen to a file, to look at a design change: SCREENS=<folder> swift test --filter screens
@Test(.enabled(if: ProcessInfo.processInfo.environment["SCREENS"] != nil))
func screens() throws {
    let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SCREENS"] ?? "")
    let dictation = Dictation(project: folder, folder: folder)
    func draw(_ name: String, dark: Bool = false, _ view: some View) throws {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        let window = NSWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window.contentView = host
        RunLoop.main.run(until: .now + 0.3)
        let image = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: image)
        try image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
    }
    try draw("settings", SettingsWindow(dictation: dictation))
    try draw("settings-dark", dark: true, SettingsWindow(dictation: dictation))
    try draw("popover", Popover(dictation: dictation))
    try draw("voice", VoiceWindow(dictation: dictation))
    try draw("pill", Pill(dictation: dictation).padding(20))
    try draw("ring", PressRing(dictation: dictation).frame(width: 18, height: 18).padding(20))
    try draw("glow", EdgeGlow(dictation: dictation).frame(width: 400, height: 250))
}
