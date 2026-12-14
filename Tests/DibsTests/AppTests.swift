import AppKit
import SwiftUI
import Testing
@testable import Dibs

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

@Test func aLongPressLastsUntilTheFingerLifts() {
    var press = LongPress()
    press.down(at: .zero)
    let started = press.waited(at: CGPoint(x: 1, y: 1))
    let ended = press.up(), endedAgain = press.up()
    #expect(started && ended && !endedAgain)
}

@Test func clicksAndDragsAreNotLongPresses() {
    var click = LongPress()
    click.down(at: .zero)
    let clickEnded = click.up(), clickStarted = click.waited(at: .zero)
    #expect(!clickEnded && !clickStarted)

    var drag = LongPress()
    drag.down(at: .zero)
    let dragStarted = drag.waited(at: CGPoint(x: 30, y: 0)), dragEnded = drag.up()
    #expect(!dragStarted && !dragEnded)
}

/// Draws each screen to a file, to look at a design change: SCREENS=<folder> swift test --filter screens
@Test(.enabled(if: ProcessInfo.processInfo.environment["SCREENS"] != nil))
func screens() async throws {
    let folder = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SCREENS"] ?? "")
    let dictation = Dictation(project: folder, folder: folder)
    let preferences = Preferences()
    func draw(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.padding(SoftWindow.margin).background(Color(hex: 0xC9D1DA)))
        renderer.scale = 2
        let image = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        try image.representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name).png"))
    }
    try draw("settings", SettingsWindow(dictation: dictation, preferences: preferences, window: nil) {})
    try draw("popover", Popover(dictation: dictation, preferences: preferences) {} openWelcome: {})
    await dictation.load()  // The folder has no models.
    try draw("welcome", WelcomeWindow(dictation: dictation, window: nil))
    try draw("voice", VoiceWindow(dictation: dictation, window: nil))
    try draw("pill", Pill(isListening: true, level: 0.8))
    try draw("pill-short", Pill(isListening: true, level: 0.8, text: "Next would be"))
    try draw("pill-long", Pill(isListening: true, level: 0.8, text: String(repeating: "Next would be to close the open window and check. ", count: 4)))
    try draw("notice", Notice(text: "Did not recognize your voice."))
    try draw("ring", PressRing(dictation: dictation).frame(width: 18, height: 18))
    if let screen = NSScreen.main {
        let size = screen.frame.size, outline = EdgeGlow.outline(of: screen)
        for (name, color, strength) in [("glow", Theme.blue, 1.0), ("glow-quiet", Theme.grey, 0.5)] {
            let light = try #require(EdgeGlow.draw(outline, size: size, scale: 2, color: NSColor(color), strength: strength))
            for (kind, back) in [("light", Color.white), ("dark", Color(hex: 0x1E1E22))] {
                try draw("\(name)-\(kind)", ZStack {
                    back
                    Image(decorative: light.far, scale: 0.5)
                    Image(decorative: light.near, scale: 2)
                }.frame(width: size.width, height: size.height).clipShape(Path(outline).applying(.init(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: size.height))).background(.black))
            }
        }
    }
}
