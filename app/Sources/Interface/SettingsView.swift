import SwiftUI

struct SettingsView: View {
    @Bindable var dictation: Dictation
    @Bindable var preferences: Preferences
    let setUpVoice: () -> Void
    @AppStorage("showsAdvanced") private var showsAdvanced = false

    var body: some View {
        Form {
            Section {
                picker("Show", $preferences.display, \.label)
                picker("Start with", $preferences.trigger, \.label)
                picker("Talking", $preferences.talking, \.label)
                picker("Text appears", $preferences.textAppears, \.label)
            }
            Section {
                DisclosureGroup("Advanced", isExpanded: $showsAdvanced) {}
                if showsAdvanced {  // Inside the group they would not look like the rows above.
                    LabeledContent("My voice") {
                        Button("Set Up Again…", action: setUpVoice).disabled(!dictation.canRecordVoice)
                    }
                    model
                    Toggle("Keep recordings", isOn: $dictation.keepsAudio).toggleStyle(.switch).controlSize(.mini)
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 420)
    }

    private func picker<Choice: Hashable & CaseIterable>(
        _ title: String, _ selection: Binding<Choice>, _ label: @escaping (Choice) -> String
    ) -> some View where Choice.AllCases: RandomAccessCollection {
        Picker(title, selection: selection) {
            ForEach(Choice.allCases, id: \.self) { Text(label($0)) }
        }
        .pickerStyle(.menu)
    }

    @ViewBuilder private var model: some View {
        let download = dictation.download
        if let progress = download.progress {
            LabeledContent("Model") {
                HStack {
                    ProgressView(value: progress).frame(width: 120)
                    Button("Cancel") { download.cancel() }.disabled(download.isPreparing)
                }
            }
        } else {
            let choice = Binding { dictation.precision } set: { new in Task { await dictation.use(new) } }
            picker("Model", choice) { precision in
                guard precision == .full, !download.hasFull else { return precision.label }
                return "\(precision.label) (\(ModelDownload.fullSize.formatted(.byteCount(style: .file))) download)"
            }
            .disabled(!dictation.canRecordVoice)
        }
    }
}
