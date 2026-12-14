import SwiftUI

struct SettingsWindow: View {
    @Bindable var dictation: Dictation
    @Bindable var preferences: Preferences
    let window: NSWindow?
    let setUpVoice: () -> Void

    var body: some View {
        WindowPanel(window: window, title: "Settings", width: 560) {
            VStack(alignment: .leading, spacing: 10) {
                heading("While I dictate, show")
                HStack(spacing: 12) {
                    ForEach(Display.allCases, id: \.self) { choice in
                        Button { preferences.display = choice } label: {
                            VStack(spacing: 12) {
                                Thumbnail(display: choice)
                                Text(choice.label).font(.system(size: 13)).lineLimit(1)
                            }
                        }
                        .buttonStyle(Card(isSelected: preferences.display == choice))
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                heading("Start with")
                HStack(spacing: 12) {
                    ForEach(Trigger.allCases, id: \.self) { choice in
                        let isSelected = preferences.trigger == choice
                        Button { preferences.trigger = choice } label: {
                            HStack(spacing: 10) {
                                Text(choice.label)
                                if choice == .keyboard { Text(Shortcut.name) }
                            }
                        }
                        .buttonStyle(SoftButton(isChosen: isSelected))
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 10) {
                    heading("Talking")
                    SegmentedPicker(choices: Talking.allCases, selection: $preferences.talking, label: \.label)
                }
                VStack(alignment: .leading, spacing: 10) {
                    heading("Text appears")
                    SegmentedPicker(choices: TextAppears.allCases, selection: $preferences.textAppears, label: \.label)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                heading("Model")
                SegmentedPicker(
                    choices: Precision.allCases,
                    selection: Binding { dictation.precision } set: { new in Task { await dictation.use(new) } }, label: modelLabel
                )
                .disabled(!dictation.canRecordVoice)
            }
            HStack(spacing: 12) {
                Button("Set up my voice again", action: setUpVoice)
                    .buttonStyle(SoftButton())
                    .disabled(!dictation.canRecordVoice)
                Toggle("Keep audio", isOn: $dictation.keepsAudio).toggleStyle(SoftSwitch())
            }
        }
        .animation(.easeOut(duration: 0.15), value: preferences.display)
        .animation(.easeOut(duration: 0.15), value: preferences.trigger)
    }

    private func modelLabel(_ precision: Precision) -> String {
        let download = dictation.download
        guard precision == .full, !download.hasFull else { return precision.label }
        if let progress = download.progress { return "Downloading \(progress.formatted(.percent.precision(.fractionLength(0))))" }
        return "\(precision.label)   \(ModelDownload.fullSize.formatted(.byteCount(style: .file)))"
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.quietText).accessibilityAddTraits(.isHeader)
    }
}

private struct Card: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isSelected ? Theme.strongText : Theme.quietText)
            .padding(.top, 16)
            .padding(.bottom, 14)
            .frame(maxWidth: .infinity)
            .pillow(
                isSelected ? Color.white : Theme.control, in: .rect(cornerRadius: 18), rim: isSelected ? Theme.softBlue : .white,
                width: isSelected ? 2 : 1)
            .contentShape(.rect(cornerRadius: 18))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct Thumbnail: View {
    let display: Display

    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Theme.well)
            .overlay(alignment: .topTrailing) {
                if display == .icon { Circle().fill(Theme.red).frame(width: 7, height: 7).padding(7) }
            }
            .overlay(alignment: .bottom) {
                if display == .pill { Capsule().fill(Theme.blue).frame(width: 28, height: 8).padding(.bottom, 6) }
            }
            .overlay {
                if display == .caret { Capsule().fill(Theme.blue).frame(width: 3, height: 14) }
                if display == .glow {
                    RoundedRectangle(cornerRadius: 10).stroke(Theme.blue.opacity(0.6), lineWidth: 10).blur(radius: 5)
                    RoundedRectangle(cornerRadius: 10).stroke(Theme.blue.opacity(0.6), lineWidth: 3).blur(radius: 1.5)
                }
            }
            .clipShape(.rect(cornerRadius: 10))
            .frame(width: 72, height: 46)
            .accessibilityHidden(true)
    }
}
