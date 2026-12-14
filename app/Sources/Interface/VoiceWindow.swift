import SwiftUI

struct VoiceWindow: View {
    let dictation: Dictation
    let window: NSWindow?
    @State var isDone = false

    var body: some View {
        WindowPanel(window: window, title: "Read this out loud, alone", width: 520) {
            script
                .font(.system(size: 24))
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .animation(.easeOut(duration: 0.2), value: dictation.reading.read)
                .accessibilityLabel(Dictation.script)
            if let problem = dictation.problem { Text(problem).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true) }
            bottom.frame(height: 44)
        }
    }

    /// Each word turns dark once it is heard.
    private var script: Text {
        let reading = dictation.reading
        var text = AttributedString()
        for (index, word) in reading.words.enumerated() {
            var part = AttributedString(word + " ")
            part.foregroundColor = index < reading.read || isDone ? Theme.strongText : Theme.unreadText
            text += part
        }
        return Text(text)
    }

    @ViewBuilder private var bottom: some View {
        if isDone {
            Label("Got it", systemImage: "checkmark").font(.system(size: 15, weight: .medium)).frame(maxWidth: .infinity)
        } else {
            switch dictation.state {
            case .recordingVoice, .checkingVoice: SpeechBar(progress: dictation.reading.progress)
            case .startingMicrophone: ProgressView().controlSize(.small).frame(maxWidth: .infinity)
            default:
                Button("Start") {
                    Task {
                        guard await dictation.setUpVoice() else { return }
                        isDone = true
                        try? await Task.sleep(for: .seconds(1.2))
                        window?.close()
                        isDone = false
                    }
                }
                .buttonStyle(SoftButton(isChosen: true))
                .keyboardShortcut(.defaultAction)
                .disabled(!dictation.canRecordVoice)
            }
        }
    }
}

/// Fills with speech, not time.
private struct SpeechBar: View {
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
