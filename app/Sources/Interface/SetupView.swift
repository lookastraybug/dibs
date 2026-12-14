import SwiftUI

/// Which step the setup window is on. It follows what Dibs still needs.
@Observable
final class Setup {
    enum Step: Int { case models = 1, voice, typing }

    let dictation: Dictation
    /// Only the voice, from Settings.
    var isOnlyVoice = false
    private(set) var isVoiceDone = false
    /// Until the last word about the voice has been shown.
    private var isReading = false
    @ObservationIgnored var close: () -> Void = {}

    init(dictation: Dictation) { self.dictation = dictation }

    var step: Step {
        if isOnlyVoice || isReading { return .voice }
        switch dictation.state {
        case .needsModels, .loading, .failed: return .models
        case .needsVoice, .startingMicrophone, .recordingVoice, .checkingVoice: return .voice
        case .ready, .listening, .transcribing: return .typing
        }
    }

    func readAloud() async {
        isReading = true
        defer { isReading = false }
        guard await dictation.setUpVoice() else { return }
        isVoiceDone = true
        try? await Task.sleep(for: .seconds(1.2))
        isVoiceDone = false
        if isOnlyVoice || dictation.canType { close() }
    }
}

struct SetupView: View {
    let setup: Setup
    let preferences: Preferences

    var body: some View {
        VStack(spacing: 20) {
            switch setup.step {
            case .models: ModelsStep(dictation: setup.dictation)
            case .voice: VoiceStep(setup: setup)
            case .typing: TypingStep()
            }
        }
        .controlSize(.large)
        .padding(24)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .modifier(WindowBackground())
        .themed(preferences.theme)
    }
}

private struct ModelsStep: View {
    let dictation: Dictation
    @Environment(\.theme) private var theme

    var body: some View {
        let download = dictation.download
        Text("Speech models").font(theme.font(.title))
        if let problem = dictation.problem { Text(problem).multilineTextAlignment(.center) }
        if let progress = download.progress {
            ThemedProgress(value: progress)
            Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit()
            Button("Cancel") { download.cancel() }.keyboardShortcut(.cancelAction).themedButton().disabled(download.isPreparing)
        } else if dictation.state == .needsModels {
            Button("Download \(ModelDownload.size.formatted(.byteCount(style: .file)))") { Task { await dictation.getModels() } }
                .themedButton(isMain: true)
                .keyboardShortcut(.defaultAction)
        } else if dictation.state == .failed {
            Button("Try Again") { Task { await dictation.load() } }.themedButton(isMain: true).keyboardShortcut(.defaultAction)
        } else {
            ProgressView()
        }
    }
}

private struct VoiceStep: View {
    let setup: Setup
    @Environment(\.theme) private var theme

    var body: some View {
        let dictation = setup.dictation
        Text("Read this out loud, alone").font(theme.font(.headline))
        script
            .font(theme.font(.script))
            .lineSpacing(6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .animation(.easeOut(duration: 0.2), value: dictation.reading.read)
            .accessibilityLabel(Dictation.script)
        if let problem = dictation.problem { Text(problem).fixedSize(horizontal: false, vertical: true) }
        Group {
            if setup.isVoiceDone {
                Label("Got it", systemImage: "checkmark").font(theme.font(.headline))
            } else {
                switch dictation.state {
                case .recordingVoice, .checkingVoice: ThemedProgress(value: dictation.reading.progress)  // Fills with speech, not time.
                case .startingMicrophone: ProgressView().controlSize(.small)
                default:
                    Button("Start") { Task { await setup.readAloud() } }
                        .themedButton(isMain: true)
                        .keyboardShortcut(.defaultAction)
                        .disabled(!dictation.canRecordVoice)
                }
            }
        }
        .frame(height: 32)
    }

    /// Each word turns dark once it is heard.
    private var script: Text {
        let reading = setup.dictation.reading
        var text = AttributedString()
        for (index, word) in reading.words.enumerated() {
            var part = AttributedString(word + " ")
            part.foregroundColor = index < reading.read || setup.isVoiceDone ? Color(theme.colors.text) : Color(theme.colors.secondary)
            text += part
        }
        return Text(text)
    }
}

private struct TypingStep: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("Let Dibs type for you").font(theme.font(.title))
        Button("Open System Settings…") { Typing.askPermission() }.themedButton(isMain: true).keyboardShortcut(.defaultAction)
    }
}
