import Foundation
import Observation

enum Display: String, CaseIterable {
    /// A saved "caret", from before it was dropped, becomes the pill.
    case icon, pill, glow

    var label: String {
        switch self {
        case .icon: "Icon only"
        case .pill: "Pill"
        case .glow: "Screen glow"
        }
    }
}

enum Trigger: String, CaseIterable {
    case keyboard, fn, custom, trackpad

    var label: String {
        switch self {
        case .keyboard: TalkKey.optionSpace.label
        case .fn: TalkKey.fn.label
        case .custom: "Custom…"
        case .trackpad: "Trackpad long press"
        }
    }
}

enum Talking: String, CaseIterable {
    case hold, tap

    var label: String {
        switch self {
        case .tap: "Tap to toggle"
        case .hold: "Push to talk"
        }
    }
}

enum TextAppears: String, CaseIterable {
    case after, live

    var label: String {
        switch self {
        case .after: "When I finish"
        case .live: "As I speak"
        }
    }
}

@Observable
final class Preferences {
    var display = saved("display") ?? Display.pill {
        didSet {
            UserDefaults.standard.set(display.rawValue, forKey: "display")
            if display == .icon, !showsInMenuBar { showsInMenuBar = true }  // The icon is what shows.
        }
    }
    var trigger = saved("trigger") ?? Trigger.keyboard {
        didSet { UserDefaults.standard.set(trigger.rawValue, forKey: "trigger") }
    }
    /// While the next key press is the choice.
    var isChoosingKey = false
    /// Chosen with "Custom…".
    var customKey = UserDefaults.standard.data(forKey: "customKey").flatMap { try? JSONDecoder().decode(TalkKey.self, from: $0) } {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(customKey), forKey: "customKey") }
    }
    /// The key that starts a dictation. ⌥ Space keeps working beside the trackpad and fn, until a key is chosen.
    var keys: [TalkKey] {
        switch trigger {
        case .keyboard, .trackpad: [.optionSpace]
        case .fn: [.optionSpace, .fn]
        case .custom: [customKey ?? .optionSpace]
        }
    }
    var textAppears = saved("textAppears") ?? TextAppears.after {
        didSet { UserDefaults.standard.set(textAppears.rawValue, forKey: "textAppears") }
    }
    /// Dibs keeps running without its icon. Opening the app again shows the settings.
    var showsInMenuBar = UserDefaults.standard.object(forKey: "showsInMenuBar") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(showsInMenuBar, forKey: "showsInMenuBar")
            if !showsInMenuBar, display == .icon { display = .pill }  // Or nothing would show at all.
        }
    }

    /// A trackpad press starts talking only over a place to type.
    var onlyInTextFields = UserDefaults.standard.object(forKey: "onlyInTextFields") as? Bool ?? true {
        didSet { UserDefaults.standard.set(onlyInTextFields, forKey: "onlyInTextFields") }
    }

    var theme = saved("theme") ?? Theme.native {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme") }
    }
    var talking = saved("talking") ?? Talking.tap {
        didSet { UserDefaults.standard.set(talking.rawValue, forKey: "talking") }
    }
}

private func saved<Choice: RawRepresentable<String>>(_ key: String) -> Choice? {
    UserDefaults.standard.string(forKey: key).flatMap { Choice(rawValue: $0) }
}
