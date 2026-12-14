import SwiftUI

struct Popover: View {
    let dictation: Dictation
    let preferences: Preferences
    let openSettings: () -> Void
    let openWelcome: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                Circle().fill(dotColor).frame(width: 10, height: 10)
                Text(dictation.status).fontWeight(.semibold).foregroundStyle(Theme.strongText)
                Spacer()
                if preferences.trigger == .keyboard { Text(Shortcut.name).foregroundStyle(Theme.quietText) }
            }
            .padding(.horizontal, 14)
            .frame(height: 36)
            .pillow(.white, shadow: .black.opacity(0.05), radius: 2, y: 1)
            .accessibilityElement(children: .combine)
            if let problem = dictation.problem {
                Text(problem)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
            }
            if dictation.untypedText != nil { Button("Copy text") { dictation.copyUntypedText() } }
            if !dictation.canType { Button("Allow typing…") { Typing.askPermission() } }
            if dictation.state == .needsModels { Button("Show download", action: openWelcome) }
            Button("Settings…", action: openSettings).keyboardShortcut(",")
            Button("Quit Dibs") { NSApp.terminate(nil) }.keyboardShortcut("q").foregroundStyle(Theme.quietText)
        }
        .buttonStyle(RowButton())
        .font(.system(size: 14))
        .foregroundStyle(Theme.text)
        .padding(8)
        .frame(width: 260)
        .pillow(Theme.panel, in: .rect(cornerRadius: 24), shadow: .black.opacity(0.18), radius: 14, y: 8)
    }

    private var dotColor: Color {
        switch dictation.state {
        case .listening, .recordingVoice: Theme.red
        case .ready: dictation.problem == nil ? Theme.green : Theme.amber
        case .needsModels, .needsVoice, .failed: Theme.amber
        default: Theme.grey
        }
    }
}

private struct RowButton: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
            .background(.black.opacity(configuration.isPressed ? 0.09 : isHovered ? 0.05 : 0), in: .capsule)
            .contentShape(.capsule)
            .onHover { isHovered = $0 }
    }
}

extension Dictation {
    var status: String {
        switch state {
        case .needsModels: download.progress.map { "Downloading \($0.formatted(.percent.precision(.fractionLength(0))))" } ?? "Download needed"
        case .loading: "Loading"
        case .needsVoice: "Set up your voice"
        case .ready: "Ready"
        case .startingMicrophone, .listening, .recordingVoice: "Listening"
        case .checkingVoice: "Checking"
        case .transcribing: "Typing"
        case .failed: "Not working"
        }
    }

    /// The menu bar icon.
    var symbol: String {
        switch state {
        case .needsModels: download.progress == nil ? "mic.slash" : "arrow.down"
        case .needsVoice, .failed: "mic.slash"
        case .ready where problem != nil: "mic.badge.xmark"
        case .startingMicrophone, .listening, .recordingVoice: "mic.fill"
        case .loading, .checkingVoice, .transcribing: "ellipsis"
        case .ready: "mic"
        }
    }
}
