import SwiftUI

struct VoiceWindow: View {
    let dictation: Dictation
    let window: NSWindow?

    var body: some View {
        WindowPanel(window: window, title: "Read this aloud, alone", width: 480) {
            Text("Look at the login page and find out why the button stays disabled after I enter my password. Fix the bug, then write a test for it.")
                .font(.system(size: 20, weight: .medium))
                .lineSpacing(6)
                .foregroundStyle(Theme.strongText)
                .fixedSize(horizontal: false, vertical: true)
            if let problem = dictation.problem { Text(problem).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true) }
            switch dictation.state {
            case .recordingVoice(let since): RecordingBar(since: since)
            case .startingMicrophone, .checkingVoice: ProgressView().controlSize(.small).frame(maxWidth: .infinity, minHeight: 44)
            default:
                Button("Record") {
                    Task { if await dictation.recordVoice() { window?.close() } }
                }
                .buttonStyle(SoftButton(isChosen: true))
                .keyboardShortcut(.defaultAction)
                .disabled(!dictation.canRecordVoice)
            }
        }
    }
}

/// Fills up over the length of the recording.
private struct RecordingBar: View {
    let since: Date

    var body: some View {
        TimelineView(.animation) { time in
            let done = min(max(time.date.timeIntervalSince(since) / Dictation.enrollmentSeconds, 0), 1)
            GeometryReader { space in
                Capsule().fill(Theme.softBlue).frame(width: max(space.size.height, space.size.width * done))
            }
        }
        .padding(5)
        .frame(height: 44)
        .pillow()
        .accessibilityElement()
        .accessibilityLabel("Recording")
    }
}
