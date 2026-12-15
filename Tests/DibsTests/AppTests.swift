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
    (Dictation.State.ready, "Start Dictation"), (.listening, "Stop Dictation"), (.needsVoice, "Set Up My Voice"),
    (.needsModels, "Set Up Dibs"), (.failed, "Could not load the speech models"),
])
func theMenuStartsWithWhatCanBeDone(state: Dictation.State, first: String) {
    let folder = FileManager.default.temporaryDirectory
    let dictation = Dictation(project: folder, folder: folder)
    dictation.pretend(state)
    let menu = StatusMenu(dictation: dictation, preferences: Preferences(), openSettings: {}, openSetup: {})
    menu.menuNeedsUpdate(menu.menu)
    #expect(menu.menu.items.first?.title == first)
    #expect(menu.menu.items.suffix(2).map(\.title) == ["Settings", "Quit Dibs"])
}

@Test func `the menu shows only the shortcut that starts dictation`() {
    let folder = FileManager.default.temporaryDirectory
    let dictation = Dictation(project: folder, folder: folder)
    dictation.pretend(.ready)
    let preferences = Preferences(), before = preferences.trigger
    defer { preferences.trigger = before }
    let menu = StatusMenu(dictation: dictation, preferences: preferences, openSettings: {}, openSetup: {})
    for (trigger, key) in [(Trigger.keyboard, " "), (.trackpad, ""), (.fn, "")] {
        preferences.trigger = trigger
        menu.menuNeedsUpdate(menu.menu)
        #expect(menu.menu.items.first { $0.title == "Start Dictation" }?.keyEquivalent == key)
    }
    preferences.trigger = .trackpad
    #expect(preferences.keys.isEmpty)
    preferences.trigger = .fn
    #expect(preferences.keys == [.fn])
}

@Test func `the voice cannot be read before its models are loaded`() async {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let dictation = Dictation(project: folder, folder: folder)
    await dictation.load()
    #expect(dictation.state == .needsModels)
    #expect(!dictation.canSetUpVoice)
    #expect(await dictation.setUpVoice() == false)
    #expect(!dictation.hearsSound)
}

@Test func `live words count once two updates agree`() {
    #expect(agreed("look at the", "look at the login page") == "look at the")
    #expect(agreed("look at the lock", "look at the login page") == "look at the")
    #expect(agreed("look at it. No", "") == "")
}

@Test func `live words go away only when two updates say so`() {
    var sure = SureText()
    for update in ["look at", "look at the", "look", "look at the", "look at the login"] { sure.hear(update) }
    #expect(sure.text == "look at the")
    for update in ["look", "look", "look"] { sure.hear(update) }
    #expect(sure.text == "look")
}

@Test func `only the letters that changed are replaced`() {
    #expect(change(from: "look up", to: "look at it") == (kept: 5, removed: 2, added: "at it"))
    #expect(change(from: "", to: "hi") == (kept: 0, removed: 0, added: "hi"))
    #expect(change(from: "ok 👍🏽 a", to: "ok 👍🏽 b") == (kept: 8, removed: 1, added: "b"))
}

@Test func `talk keys have names, and letters alone are not allowed`() {
    let command = NSEvent.ModifierFlags.command.rawValue
    #expect(TalkKey.optionSpace.label == "⌥ Space")
    #expect(TalkKey(code: 61, modifiers: 0).label == "Right ⌥")
    #expect(TalkKey(code: 2, modifiers: command, letter: "d").label == "⌘D")
    #expect(!TalkKey(code: 2, modifiers: 0, letter: "d").isUsable)
    #expect(TalkKey(code: 96, modifiers: 0).isUsable)
}

@Suite(.serialized) struct LoneKeyTests {
    private func press(_ code: UInt16, _ flags: NSEvent.ModifierFlags, kind: NSEvent.EventType = .flagsChanged) throws {
        LoneKey.received(try #require(NSEvent.keyEvent(
            with: kind, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil, characters: "",
            charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)))
    }

    private func record(isTap: Bool, _ steps: () async throws -> Void) async rethrows -> [Bool] {
        var changes: [Bool] = []
        LoneKey.handle { changes.append($0) }
        LoneKey.watch(.fn, isTap: isTap)
        defer { LoneKey.watch(nil, isTap: false) }
        try await steps()
        return changes
    }

    @Test func `holding fn talks, and letting go stops`() async throws {
        #expect(try await record(isTap: false) {
            try press(63, .function)
            try await Task.sleep(for: .seconds(0.4))
            try press(63, [])
        } == [true, false])
    }

    @Test func `fn with another key does nothing`() async throws {
        for isTap in [false, true] {
            #expect(try await record(isTap: isTap) {
                try press(63, .function)
                try press(0, .function, kind: .keyDown)
                try await Task.sleep(for: .seconds(0.4))
                try press(63, [])
            } == [])
        }
    }

    @Test func `a short press does nothing when holding, and starts when tapping`() async throws {
        #expect(try await record(isTap: false) { try press(63, .function); try press(63, []) } == [])
        #expect(try await record(isTap: true) { try press(63, .function); try press(63, []) } == [true, false])
    }
}
