import Foundation
import Observation

enum Display: String, CaseIterable {
    case icon, pill, caret, glow

    var label: String {
        switch self {
        case .icon: "Icon only"
        case .pill: "Pill"
        case .caret: "Caret"
        case .glow: "Screen glow"
        }
    }
}

enum Trigger: String, CaseIterable {
    case keyboard, trackpad

    var label: String {
        switch self {
        case .keyboard: Shortcut.name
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
        didSet { UserDefaults.standard.set(display.rawValue, forKey: "display") }
    }
    var trigger = saved("trigger") ?? Trigger.keyboard {
        didSet { UserDefaults.standard.set(trigger.rawValue, forKey: "trigger") }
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
    /// What can be shown while dictating.
    var displays: [Display] { Display.allCases.filter { $0 != .icon || showsInMenuBar } }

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
