import SwiftUI

struct SettingsView: View {
    @Bindable var dictation: Dictation
    @Bindable var preferences: Preferences
    let setUpVoice: () -> Void
    @AppStorage("showsAdvanced") private var showsAdvanced = false

    private var theme: Theme { preferences.theme }

    var body: some View {
        Group {
            if theme == .native {
                Form { groups }.formStyle(.grouped).scrollDisabled(true)
            } else {
                VStack(spacing: 16) { groups }.labeledContentStyle(ThemedRow()).padding(20)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 420)
        .modifier(WindowBackground())
        .themed(theme)
    }

    @ViewBuilder private var groups: some View {
        group {
            picker("Show", $preferences.display, \.label)
            picker("Start with", $preferences.trigger, \.label)
            picker("Talking", $preferences.talking, \.label)
            picker("Text appears", $preferences.textAppears, \.label)
            picker("Theme", $preferences.theme, \.label)
        }
        group {
            DisclosureGroup("Advanced", isExpanded: $showsAdvanced) {}
            if showsAdvanced {  // Inside the disclosure group they would not look like the rows above.
                LabeledContent("My voice") {
                    Button("Set Up Again…", action: setUpVoice).themedButton().disabled(!dictation.canRecordVoice)
                }
                model
                if theme == .native {
                    Toggle("Keep recordings", isOn: $dictation.keepsAudio).toggleStyle(.switch).controlSize(.mini)
                } else {
                    LabeledContent("Keep recordings") {
                        Toggle("Keep recordings", isOn: $dictation.keepsAudio).toggleStyle(RaisedCheckbox())
                    }
                }
            }
        }
    }

    @ViewBuilder private func group(@ViewBuilder _ rows: () -> some View) -> some View {
        if theme == .native {
            Section(content: rows)
        } else {
            let colors = theme.colors, shape = RoundedRectangle(cornerRadius: theme == .aqua ? 6 : 5)
            VStack(spacing: 0) {
                Group(subviews: rows()) { rows in
                    ForEach(rows) { row in
                        if row.id != rows.first?.id { Color(colors.hairline).opacity(0.6).frame(height: 1) }
                        row.frame(maxWidth: .infinity, minHeight: 38, alignment: .leading)
                    }
                }
            }
            .padding(.horizontal, 12)
            .background(Color(colors.surface), in: shape)
            .overlay { shape.strokeBorder(Color(colors.hairline)) }
        }
    }

    @ViewBuilder private func picker<Choice: Hashable & CaseIterable>(
        _ title: String, _ selection: Binding<Choice>, _ label: @escaping (Choice) -> String
    ) -> some View where Choice.AllCases: RandomAccessCollection {
        let picker = Picker(title, selection: selection) {
            ForEach(Choice.allCases, id: \.self) { Text(label($0)) }
        }
        if theme == .native {
            picker.pickerStyle(.menu).tint(nil)  // Or the values turn blue.
        } else {
            LabeledContent(title) {
                Menu { picker.pickerStyle(.inline).labelsHidden() } label: { Text(label(selection.wrappedValue)) }
                    .menuStyle(.button)
                    .buttonStyle(PopUpStyle())
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel(title)
                    .accessibilityValue(label(selection.wrappedValue))
            }
        }
    }

    @ViewBuilder private var model: some View {
        let download = dictation.download
        if let progress = download.progress {
            LabeledContent("Model") {
                HStack {
                    ThemedProgress(value: progress).frame(width: 120)
                    Button("Cancel") { download.cancel() }.themedButton().disabled(download.isPreparing)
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

private struct ThemedRow: LabeledContentStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer()
            configuration.content
        }
    }
}
