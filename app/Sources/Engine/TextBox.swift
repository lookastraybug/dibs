import AppKit

/// The text box someone is using in another app, read and changed through Accessibility. Needs the same permission as
/// typing. Not every app answers.
struct TextBox {
    let element: AXUIElement
    let app: pid_t

    /// The one with the text cursor, in `app` or in the app in front.
    static func focused(in app: pid_t? = nil) -> TextBox? {
        guard let app = app ?? NSWorkspace.shared.frontmostApplication?.processIdentifier else { return nil }
        let application = AXUIElementCreateApplication(app)
        AXUIElementSetMessagingTimeout(application, 0.2)
        guard let focused = value(kAXFocusedUIElementAttribute, of: application), CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return nil }
        let element = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.2)
        let box = TextBox(element: element, app: app)
        return box.selection == nil ? nil : box
    }

    /// Electron apps and browsers describe their pages only once someone asks, each in their own way. The answer takes a
    /// moment.
    static func wake(_ app: pid_t) {
        let application = AXUIElementCreateApplication(app)
        AXUIElementSetMessagingTimeout(application, 0.2)
        if AXUIElementSetAttributeValue(application, "AXManualAccessibility" as CFString, kCFBooleanTrue) == .success { return }
        guard focused(in: app) == nil else { return }  // It answers already.
        AXUIElementSetAttributeValue(application, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
    }

    // MARK: Text

    /// In UTF-16 units, like everything here.
    var selection: Range<Int>? {
        var range = CFRange()
        guard let value = Self.value(kAXSelectedTextRangeAttribute, of: element), CFGetTypeID(value) == AXValueGetTypeID(),
            AXValueGetValue(value as! AXValue, .cfRange, &range), range.location >= 0, range.length >= 0
        else { return nil }
        return range.location..<range.location + range.length
    }

    func select(_ range: Range<Int>) -> Bool {
        guard let value = Self.axRange(range) else { return false }
        return AXUIElementSetAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, value) == .success
    }

    func replaceSelection(with text: String) -> Bool {
        AXUIElementSetAttributeValue(element, kAXSelectedTextAttribute as CFString, text as CFString) == .success
    }

    func text(in range: Range<Int>) -> String? {
        if range.isEmpty { return "" }
        // Web pages keep a space at the end as a hard one.
        if let text = ask(kAXStringForRangeParameterizedAttribute, about: range) as? String { return text.replacing("\u{a0}", with: " ") }
        guard let all = Self.value(kAXValueAttribute, of: element) as? NSString, range.upperBound <= all.length else { return nil }
        return all.substring(with: NSRange(range)).replacing("\u{a0}", with: " ")
    }

    /// Whether text can be put in. Never true for passwords.
    var takesText: Bool {
        Self.value(kAXSubroleAttribute, of: element) as? String != kAXSecureTextFieldSubrole
            && [kAXSelectedTextAttribute, kAXSelectedTextRangeAttribute].allSatisfy {
                var isSettable = DarwinBoolean(false)
                return AXUIElementIsAttributeSettable(element, $0 as CFString, &isSettable) == .success && isSettable.boolValue
            }
    }

    // MARK: Asking

    private func ask(_ question: String, about range: Range<Int>) -> CFTypeRef? {
        guard let value = Self.axRange(range) else { return nil }
        var answer: CFTypeRef?
        return AXUIElementCopyParameterizedAttributeValue(element, question as CFString, value, &answer) == .success ? answer : nil
    }

    private static func axRange(_ range: Range<Int>) -> AXValue? {
        var range = CFRange(location: range.lowerBound, length: range.count)
        return AXValueCreate(.cfRange, &range)
    }

    private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}

/// What to change to turn one text into another, so letters that stay are left alone.
nonisolated func change(from old: String, to new: String) -> (kept: Int, removed: Int, added: String) {
    let kept = zip(old, new).prefix { $0 == $1 }.reduce(0) { $0 + String($1.0).utf16.count }
    return (kept, old.utf16.count - kept, String(decoding: Array(new.utf16.dropFirst(kept)), as: UTF16.self))
}

/// Writes into a text box while I talk, and puts the final text in the same place. It only ever changes its own words.
final class LiveTyping {
    /// Web pages say yes to a new text and then ignore it, so there the changed letters are typed.
    private static var typedInto: Set<pid_t> = []

    let box: TextBox
    private let start: Int
    /// What was selected, so it can come back.
    private let original: String
    private(set) var written = ""
    private var hasWritten = false

    init?(in box: TextBox) {
        guard box.takesText, let selection = box.selection, let original = box.text(in: selection) else { return nil }
        self.box = box
        start = selection.lowerBound
        self.original = original
    }

    private var current: String { hasWritten ? written : original }
    private var place: Range<Int> { start..<start + current.utf16.count }

    /// Returns whether the text box shows it. Leaves everything alone once someone types or moves the cursor.
    func write(_ text: String) async -> Bool {
        if !hasWritten, text.isEmpty { return true }
        // Apps made with web pages can take a moment to show what was typed.
        let expected = hasWritten ? place.upperBound..<place.upperBound : place
        for _ in 0..<10 where box.selection != expected || box.text(in: place) != current { try? await Task.sleep(for: .milliseconds(50)) }
        guard box.selection == expected else { return false }
        return await put(text)
    }

    /// Replaces the words so far, even if the cursor has moved. Returns false if they were changed.
    func finish(_ text: String) async -> Bool {
        guard hasWritten else { return await write(text) }
        guard let before = box.selection else { return false }
        let end = place.upperBound
        guard await put(text) else { return false }
        if before != end..<end {
            let shift = before.lowerBound >= end ? place.upperBound - end : 0
            _ = box.select(before.lowerBound + shift..<before.upperBound + shift)
        }
        return true
    }

    /// Takes the words out again.
    func cancel() async { if hasWritten { _ = await finish(original) } }

    private func put(_ text: String) async -> Bool {
        let old = current, change = change(from: old, to: text), from = start + change.kept
        guard box.text(in: place) == old else { return false }
        if old != text {
            let changed = from..<from + change.removed
            guard box.select(changed) else { return false }
            if !Self.typedInto.contains(box.app) {
                if box.replaceSelection(with: change.added), await shows(text) {
                    written = text
                    hasWritten = true
                    return true
                }
                // Only try the other way if this one did nothing at all.
                guard !hasWritten, box.text(in: place) == old, box.selection == changed else { return false }
                Self.typedInto.insert(box.app)
            }
            await settle(on: changed)
            guard box.selection == changed else { return false }
            if change.added.isEmpty { Typing.delete(in: box.app) } else { await Typing.type(change.added, in: box.app) }
        }
        written = text
        hasWritten = true
        return await shows(text)
    }

    private func settle(on selection: Range<Int>) async {
        for _ in 0..<10 where box.selection != selection { try? await Task.sleep(for: .milliseconds(20)) }
    }

    /// Browsers answer before they have done it.
    private func shows(_ text: String) async -> Bool {
        let end = start + text.utf16.count
        for _ in 0..<20 {
            if box.text(in: start..<end) == text, box.selection == end..<end { return true }
            try? await Task.sleep(for: .milliseconds(30))
        }
        return box.text(in: start..<end) == text
    }
}
