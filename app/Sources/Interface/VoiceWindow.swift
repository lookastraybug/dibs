import SwiftUI

struct VoiceWindow: View {
    static let id = "voice"
    let dictation: Dictation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 24) {
            Text("Look at the login page and find out why the button stays disabled after I enter my password. Fix the bug, then write a test for it.")
                .font(.title2)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let problem = dictation.problem { Text(problem).foregroundStyle(.red) }
            Group {
                switch dictation.state {
                case .recordingVoice(let since):
                    ProgressView(timerInterval: since...since.addingTimeInterval(Dictation.enrollmentSeconds), countsDown: false)
                        .labelsHidden()
                        .accessibilityLabel("Recording")
                case .startingMicrophone, .checkingVoice:
                    ProgressView().controlSize(.small)
                default:
                    Button("Record") {
                        Task { if await dictation.recordVoice() { dismiss() } }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!dictation.canRecordVoice)
                }
            }
            .frame(height: 40)
        }
        .padding(24)
        .frame(width: 400)
    }
}
