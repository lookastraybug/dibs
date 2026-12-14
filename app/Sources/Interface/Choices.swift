import Foundation

enum Display: String, CaseIterable {
    case icon, pill, caret, glow, nothing
    static let key = "display"

    static var current: Self { UserDefaults.standard.string(forKey: key).flatMap(Self.init) ?? .pill }

    var label: String {
        switch self {
        case .icon: "Icon only"
        case .pill: "Pill"
        case .caret: "Pulsing caret"
        case .glow: "Edge glow"
        case .nothing: "Nothing"
        }
    }
}

enum Trigger: String, CaseIterable {
    case keyboard, trackpad
    static let key = "trigger"

    static var current: Self { UserDefaults.standard.string(forKey: key).flatMap(Self.init) ?? .keyboard }

    var label: String {
        switch self {
        case .keyboard: "Keyboard shortcut"
        case .trackpad: "Press the trackpad"
        }
    }
}
