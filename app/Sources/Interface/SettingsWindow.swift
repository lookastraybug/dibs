import SwiftUI

struct SettingsWindow: View {
    static let id = "settings"
    @Bindable var dictation: Dictation
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Display.key) private var display = Display.pill
    @AppStorage(Trigger.key) private var trigger = Trigger.keyboard

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                Text("While I dictate, show").fontWeight(.semibold)
                HStack(spacing: 8) {
                    ForEach(Display.allCases, id: \.self) { choice in
                        Button { display = choice } label: {
                            VStack(spacing: 8) {
                                Thumbnail(display: choice)
                                Text(choice.label).lineLimit(1)
                            }
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(Card(isSelected: display == choice))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("Start dictating with").fontWeight(.semibold)
                HStack(spacing: 8) {
                    ForEach(Trigger.allCases, id: \.self) { choice in
                        Button { trigger = choice } label: {
                            HStack {
                                Text(choice.label)
                                Spacer()
                                if choice == .keyboard { Text(Shortcut.name).foregroundStyle(.secondary) }
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                        }
                        .buttonStyle(Card(isSelected: trigger == choice))
                    }
                }
            }
            Divider()
            HStack {
                Text("My voice")
                Spacer()
                Button("Set up again") { openWindow.front(VoiceWindow.id) }
                    .disabled(!dictation.canRecordVoice)
            }
            Toggle(isOn: $dictation.keepsAudio) { Text("Keep audio").frame(maxWidth: .infinity, alignment: .leading) }
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 28)
        .padding(.vertical, 24)
        .frame(width: 560)
    }
}

private struct Card: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color(nsColor: .controlBackgroundColor), in: .rect(cornerRadius: 10))
            .overlay {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.accentColor : Color(nsColor: .separatorColor), lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct Thumbnail: View {
    let display: Display

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(.primary.opacity(0.1))
            .overlay(alignment: .topTrailing) {
                if display == .icon { Circle().fill(.red).frame(width: 6, height: 6).padding(5) }
            }
            .overlay(alignment: .bottom) {
                if display == .pill { Capsule().fill(.primary).frame(width: 24, height: 6).padding(.bottom, 5) }
            }
            .overlay {
                if display == .caret { Rectangle().fill(Color.accentColor).frame(width: 2, height: 12) }
                if display == .glow { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentColor, lineWidth: 2) }
            }
            .frame(width: 64, height: 40)
            .accessibilityHidden(true)
    }
}
