import Foundation
import Observation

enum Display: String, CaseIterable {
    case icon, pill, caret, glow

    var label: String {
        switch self {
        case .icon: "Icon only"
        case .pill: "Pill"
        case .caret: "Pulsing caret"
        case .glow: "Edge glow"
        }
    }
}

enum Trigger: String, CaseIterable {
    case keyboard, trackpad

    var label: String {
        switch self {
        case .keyboard: "Shortcut"
        case .trackpad: "Long-press the trackpad"
        }
    }
}

enum Talking: String, CaseIterable {
    case tap, hold

    var label: String {
        switch self {
        case .tap: "Tap on, tap off"
        case .hold: "Hold to talk"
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
    var talking = saved("talking") ?? Talking.tap {
        didSet { UserDefaults.standard.set(talking.rawValue, forKey: "talking") }
    }
}

private func saved<Choice: RawRepresentable<String>>(_ key: String) -> Choice? {
    UserDefaults.standard.string(forKey: key).flatMap { Choice(rawValue: $0) }
}
