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

/// Text has to stay readable in both modes, and on the colored controls.
@Test(arguments: [Theme.aqua, .sky], [NSAppearance.Name.aqua, .darkAqua])
func themeTextIsReadable(theme: Theme, mode: NSAppearance.Name) {
    func light(_ color: NSColor) -> Double {
        var parts = [0.0, 0.0, 0.0]
        NSAppearance(named: mode)?.performAsCurrentDrawingAppearance {
            let color = color.usingColorSpace(.sRGB) ?? .black
            parts = [color.redComponent, color.greenComponent, color.blueComponent].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        }
        return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2] + 0.05
    }
    func contrast(_ a: NSColor, _ b: NSColor) -> Double { max(light(a), light(b)) / min(light(a), light(b)) }
    let colors = theme.colors
    for back in [colors.background, colors.surface] {
        #expect(contrast(colors.text, back) >= 7)
        #expect(contrast(colors.secondary, back) >= 4.5)
    }
    #expect(contrast(colors.textOnAccent, colors.accent) >= 4.5)
}

@Test(arguments: [
    (Dictation.State.ready, "Start Dictation"), (.listening, "Stop Dictation"), (.needsVoice, "Set Up My Voice…"),
    (.needsModels, "Set Up Dibs…"), (.failed, "Could not load the speech models"),
])
func theMenuStartsWithWhatCanBeDone(state: Dictation.State, first: String) {
    let folder = FileManager.default.temporaryDirectory
    let dictation = Dictation(project: folder, folder: folder)
    dictation.pretend(state)
    let menu = StatusMenu(dictation: dictation, openSettings: {}, openSetup: {})
    menu.menuNeedsUpdate(menu.menu)
    #expect(menu.menu.items.first?.title == first)
    #expect(menu.menu.items.suffix(2).map(\.title) == ["Settings…", "Quit Dibs"])
}
