import Foundation
import Observation

enum Display: String, CaseIterable {
    case icon, pill, caret, glow

    var label: String {
        switch self {
        case .icon: "Icon"
        case .pill: "Pill"
        case .caret: "Caret"
        case .glow: "Glow"
        }
    }
}

enum Trigger: String, CaseIterable {
    case keyboard, trackpad

    var label: String {
        switch self {
        case .keyboard: Shortcut.name
        case .trackpad: "Trackpad press"
        }
    }
}

enum Talking: String, CaseIterable {
    case tap, hold

    var label: String {
        switch self {
        case .tap: "Tap"
        case .hold: "Hold"
        }
    }
}

enum TextAppears: String, CaseIterable {
    case after, live

    var label: String {
        switch self {
        case .after: "At the end"
        case .live: "Live"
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
