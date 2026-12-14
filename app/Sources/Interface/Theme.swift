import SwiftUI

/// Light, quiet and rounded. Every colour and shape of the app is here.
enum Theme {
    static let blue = Color(hex: 0x36ABF3)
    static let red = Color(hex: 0xE5484D)
    static let green = Color(hex: 0x5CC45A)
    static let amber = Color(hex: 0xEBA23A)
    static let grey = Color(hex: 0xC7C7CC)

    static let panel = Color(hex: 0xF6F6F8)
    static let control = Color(hex: 0xF0F0F2)
    static let well = Color(hex: 0xE4E4E8)

    static let strongText = Color(hex: 0x1D1D1F)
    static let text = Color(hex: 0x3A3A3C)
    static let quietText = Color(hex: 0x6A6A70)
    /// Only for large text. Any lighter is hard to read.
    static let unreadText = Color(hex: 0x87878D)
    static let textOnBlue = Color(hex: 0x0B3D66)

    static let softBlue = Color(hex: 0x8FD2FB)
    static let chosen = LinearGradient(colors: [Color(hex: 0xB9E4FF), softBlue], startPoint: .top, endPoint: .bottom)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension View {
    /// A surface with a hairline rim and a light shadow.
    func pillow(
        _ fill: some ShapeStyle = Theme.control, in shape: some InsettableShape = Capsule(style: .circular), rim: Color = .white, width: CGFloat = 1,
        shadow: Color = .black.opacity(0.08), radius: CGFloat = 3, y: CGFloat = 1.5
    ) -> some View {
        background {
            shape.fill(rim)
                .overlay { shape.inset(by: width).fill(fill) }
                .compositingGroup()
                .shadow(color: shadow, radius: radius, y: y)
        }
    }
}

/// A full-width pill, blue when it is the chosen one or the main action.
struct SoftButton: ButtonStyle {
    var isChosen = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let blue = isChosen && isEnabled
        configuration.label
            .font(.system(size: 14))
            .foregroundStyle(blue ? Theme.textOnBlue : isEnabled ? Theme.text : Theme.grey)
            .frame(maxWidth: .infinity, minHeight: 44)
            .pillow(
                blue ? AnyShapeStyle(Theme.chosen) : AnyShapeStyle(Theme.control),
                shadow: blue ? Theme.blue.opacity(0.2) : .black.opacity(0.08))
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

struct SoftSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer()
                Circle()
                    .fill(.white)
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                    .padding(3)
                    .frame(width: 44, height: 26, alignment: configuration.isOn ? .trailing : .leading)
                    .background(configuration.isOn ? AnyShapeStyle(Theme.softBlue) : AnyShapeStyle(Theme.well), in: .capsule)
            }
            .padding(.leading, 20)
            .padding(.trailing, 10)
        }
        .buttonStyle(SoftButton())
        .animation(.snappy(duration: 0.2), value: configuration.isOn)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

/// Two or more choices in one track.
struct SegmentedPicker<Choice: Hashable>: View {
    let choices: [Choice]
    @Binding var selection: Choice
    let label: (Choice) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.self) { choice in
                let isSelected = selection == choice
                Button { selection = choice } label: {
                    Text(label(choice))
                        .font(.system(size: 13))
                        .foregroundStyle(isSelected ? Theme.strongText : Theme.quietText)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background {
                            if isSelected { Capsule().fill(.white).shadow(color: .black.opacity(0.1), radius: 3, y: 1) }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Theme.well, in: .capsule)
    }
}

struct SoftBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { space in
            Capsule().fill(Theme.softBlue).frame(width: max(space.size.height, space.size.width * progress))
        }
        .frame(height: 12)
        .background(Theme.well, in: .capsule)
        .animation(.easeOut(duration: 0.4), value: progress)
        .accessibilityElement()
        .accessibilityLabel("Progress")
        .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
    }
}

/// Close and minimize. The third is grey because these windows have one size.
struct WindowDots: View {
    let window: NSWindow?

    var body: some View {
        HStack(spacing: 8) {
            dot(0xF2A0A0, "Close") { window?.close() }.keyboardShortcut("w")
            dot(0xF3D58A, "Minimize") { window?.miniaturize(nil) }.keyboardShortcut("m")
            Circle().fill(Theme.well).frame(width: 12, height: 12)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.control.shadow(.inner(color: .black.opacity(0.05), radius: 1.5, y: 1)), in: .capsule)
    }

    private func dot(_ hex: UInt32, _ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(Color(hex: hex))
                .frame(width: 12, height: 12)
                .contentShape(.circle.inset(by: -5))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}
