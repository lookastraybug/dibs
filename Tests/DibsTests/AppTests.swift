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
