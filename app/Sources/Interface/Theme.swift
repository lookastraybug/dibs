import SwiftUI

/// How the windows, the pill and the glow look. The menu is always the system's.
enum Theme: String, CaseIterable {
    case native, aqua, sky

    var label: String {
        switch self {
        case .native: "Native"
        case .aqua: "Aqua Gel"
        case .sky: "Sky Glass"
        }
    }

    var colors: Palette {
        switch self {
        case .native: .system
        case .aqua: .aqua
        case .sky: .sky
        }
    }

    /// `heading` is the title of a setup step, `hero` the name on its first page.
    enum TextRole { case count, small, body, headline, title, heading, hero, script }

    func font(_ role: TextRole) -> Font {
        guard let family else {
            return switch role {
            case .count: .system(size: 56)
            case .small: .callout
            case .body: .body
            case .headline: .headline
            case .title: .title2
            case .heading: .title
            case .hero: .largeTitle
            case .script: .system(size: 22)
            }
        }
        return switch role {
        case .count: .custom(family, size: 56)
        case .small: .custom(family, size: 12)
        case .body: .custom(family, size: 13)
        case .headline: .custom(family, size: 13).bold()
        case .title: .custom(family, size: 17)
        case .heading: .custom(family, size: 20)
        case .hero: .custom(family, size: 26)
        case .script: .custom(family, size: 22)
        }
    }

    /// The first of the theme's own typefaces that this Mac has.
    private var family: String? {
        switch self {
        case .native: nil
        case .aqua: Self.installed(["Lucida Grande"])
        case .sky: Self.installed(["Segoe UI", "Frutiger", "Myriad Pro"]) ?? ".AppleSystemUIFont"
        }
    }

    private static func installed(_ names: [String]) -> String? { names.first { NSFont(name: $0, size: 13) != nil } }
}

/// Every color has a light and a dark version.
struct Palette {
    let background, surface, text, secondary, hairline, accent, textOnAccent: NSColor

    /// Always blue, whatever the accent color in System Settings is.
    static let system = Palette(
        background: .windowBackgroundColor, surface: .controlBackgroundColor, text: .labelColor, secondary: .secondaryLabelColor,
        hairline: .separatorColor, accent: .systemBlue, textOnAccent: .alternateSelectedControlTextColor)
    static let aqua = Palette(
        background: .pair(0xEFEFEF, 0x292B2F), surface: .pair(0xFFFFFF, 0x17181B), text: .pair(0x111111, 0xF0F0F2),
        secondary: .pair(0x555555, 0xB4B6BC), hairline: .pair(0xB4B4B4, 0x0E0F11), accent: .pair(0x2F7FE8, 0x4F9BEB),
        textOnAccent: .pair(0x111111, 0x111111))
    static let sky = Palette(
        background: .pair(0xFFFFFF, 0x14222F), surface: .pair(0xEEF7FD, 0x0F1B27), text: .pair(0x0F2A40, 0xEAF4FB),
        secondary: .pair(0x47607A, 0xA9BDCF), hairline: .pair(0xC3D7E6, 0x2C4257), accent: .pair(0x1275D0, 0x55B4F5),
        textOnAccent: .pair(0xFFFFFF, 0x0F1B27))
}

extension EnvironmentValues {
    @Entry var theme = Theme.native
}

extension NSColor {
    static func pair(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light) }
    }

    nonisolated convenience init(hex: UInt32) {
        self.init(
            srgbRed: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, alpha: 1)
    }
}

extension View {
    /// Colors and type for everything inside.
    func themed(_ theme: Theme) -> some View {
        environment(\.theme, theme)
            .tint(Color(theme.colors.accent))
            .foregroundStyle(theme == .native ? AnyShapeStyle(.primary) : AnyShapeStyle(Color(theme.colors.text)))
            .font(theme.font(.body))
    }

    func themedButton(isMain: Bool = false) -> some View { modifier(ThemedButton(isMain: isMain)) }
}

private struct ThemedButton: ViewModifier {
    let isMain: Bool
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        switch theme {
        case .native where isMain: content.buttonStyle(.borderedProminent)
        case .native: content.tint(nil)  // Or its text would be blue, like a second main button.
        case .aqua, .sky: content.buttonStyle(RaisedButton(isMain: isMain))
        }
    }
}

/// The surface of the controls in Aqua Gel and Sky Glass: a colored body with light falling on its upper half.
struct Raised<S: InsettableShape>: View {
    let shape: S
    var isColored = false
    @Environment(\.theme) private var theme
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    private var base: Color {
        if isColored { return Color(theme.colors.accent) }
        return Color(theme == .sky ? .pair(0xD6EAF7, 0x24394C) : .pair(0xDDDDDD, 0x54575E))
    }

    var body: some View {
        let isDark = scheme == .dark, color = base
        shape
            .fill(LinearGradient(
                colors: [color.mix(with: .black, by: isColored ? 0.12 : 0.04), color, color.mix(with: .white, by: isDark ? 0.15 : 0.45)],
                startPoint: .top, endPoint: .bottom))
            .overlay {
                GeometryReader { space in
                    shape.inset(by: 1)
                        .fill(LinearGradient(
                            colors: [.white.opacity(isDark ? 0.35 : 0.8), .white.opacity(isDark ? 0.08 : 0.25)], startPoint: .top, endPoint: .center))
                        .mask(alignment: .top) { Rectangle().frame(height: space.size.height / 2) }
                }
            }
            .overlay { if contrast == .increased { shape.strokeBorder(Color(theme.colors.text)) } else { shape.strokeBorder(color.mix(with: .black, by: isColored ? 0.4 : 0.3), lineWidth: 0.5) } }
    }
}

private struct RaisedButton: ButtonStyle {
    let isMain: Bool
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var size

    func makeBody(configuration: Configuration) -> some View {
        let isColored = isMain && isEnabled
        configuration.label
            .foregroundStyle(Color(isColored ? theme.colors.textOnAccent : theme.colors.text))
            .padding(.horizontal, size == .large ? 20 : 12)
            .frame(minHeight: size == .large ? 32 : 24)
            .background {
                Raised(shape: RoundedRectangle(cornerRadius: theme == .aqua ? 16 : 4), isColored: isColored)
                    .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
            }
            .contentShape(.interaction, .rect.inset(by: -2))
            .contentShape(.focusEffect, .rect(cornerRadius: theme == .aqua ? 16 : 4))
            .brightness(configuration.isPressed ? -0.1 : 0)
            .opacity(isEnabled ? 1 : 0.5)
    }
}

/// A pop-up with a colored cap.
struct PopUpStyle: ButtonStyle {
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme == .aqua ? 12 : 4)
        HStack(spacing: 8) {
            configuration.label
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(Color(theme.colors.textOnAccent))
                .frame(width: 24, height: 24)
                .background { Raised(shape: Rectangle(), isColored: true) }
        }
        .padding(.leading, 12)
        .background { Raised(shape: shape) }
        .clipShape(shape)
        .contentShape(.interaction, .rect.inset(by: -2))
        .contentShape(.focusEffect, shape)
        .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
        .brightness(configuration.isPressed ? -0.1 : 0)
        .opacity(isEnabled ? 1 : 0.5)
    }
}

struct RaisedCheckbox: ToggleStyle {
    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Raised(shape: RoundedRectangle(cornerRadius: 4), isColored: configuration.isOn)
                .overlay {
                    if configuration.isOn {
                        Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)).foregroundStyle(Color(theme.colors.textOnAccent))
                    }
                }
                .frame(width: 18, height: 18)
                .shadow(color: .black.opacity(0.3), radius: 1, y: 1)
                .contentShape(.interaction, .rect.inset(by: -5))
                .contentShape(.focusEffect, .rect(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// A bar that fills, in the look of the theme.
struct ThemedProgress: View {
    let value: Double
    @Environment(\.theme) private var theme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme == .sky ? 3 : 6)
        GeometryReader { space in
            let width = value > 0 ? max(space.size.height, space.size.width * value) : 0
            if theme == .native {  // The system's bar turns grey when the window is not in front.
                shape.fill(.quaternary).overlay(alignment: .leading) { shape.fill(.tint).frame(width: width) }
            } else {
                shape.fill(Color(theme.colors.surface))
                    .overlay { shape.strokeBorder(Color(theme.colors.hairline)) }
                    .overlay(alignment: .leading) { Raised(shape: shape, isColored: true).frame(width: width) }
            }
        }
        .frame(height: theme == .native ? 6 : 12)
        .animation(.easeOut(duration: 0.4), value: value)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(value.formatted(.percent.precision(.fractionLength(0))))
    }
}

/// What is behind everything in a window.
struct WindowBackground: ViewModifier {
    @Environment(\.theme) private var theme

    func body(content: Content) -> some View {
        let colors = theme.colors
        switch theme {
        case .native: content
        case .aqua:
            content.background {
                Canvas { context, size in  // Faint pinstripes.
                    for y in stride(from: 0, to: size.height, by: 4) {
                        context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.primary.opacity(0.03)))
                    }
                }
                .background(Color(colors.background))
                .ignoresSafeArea()
            }
        case .sky:
            content
                .background(Color(colors.background), in: .rect(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).strokeBorder(Color(colors.hairline)) }
                .padding([.horizontal, .bottom], 8)
                .background {
                    BehindWindow()
                        .overlay {
                            LinearGradient(
                                colors: [Color(colors.accent).opacity(0.35), .green.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        }
                        .overlay(alignment: .top) {
                            LinearGradient(colors: [.white.opacity(0.5), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom).frame(height: 20)
                        }
                        .ignoresSafeArea()
                }
        }
    }
}

/// Blurs what is behind the window. SwiftUI's materials only blur what is inside it.
private struct BehindWindow: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
