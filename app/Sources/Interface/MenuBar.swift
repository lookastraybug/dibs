import SwiftUI

struct MenuBarIcon: View {
    let dictation: Dictation
    let overlay: Overlay
    @Environment(\.openWindow) private var openWindow
    @AppStorage(Trigger.key) private var trigger = Trigger.keyboard

    var body: some View {
        Image(systemName: symbol)
            .accessibilityLabel(dictation.status)
            .onChange(of: trigger == .trackpad && dictation.canType, initial: true) { _, enabled in
                TrackpadPress.setEnabled(enabled)
            }
            .onChange(of: dictation.state) { _, state in
                overlay.update()
                if state == .needsVoice { openWindow.front(VoiceWindow.id) }
            }
    }

    private var symbol: String {
        switch dictation.state {
        case .needsVoice, .failed: "mic.slash"
        case .ready where dictation.problem != nil: "mic.badge.xmark"
        case .loading: "ellipsis"
        case .startingMicrophone, .listening, .recordingVoice: "mic.fill"
        case .checkingVoice, .transcribing: "ellipsis"
        case .ready: "mic"
        }
    }
}

struct Popover: View {
    let dictation: Dictation
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Circle().fill(dot).frame(width: 8, height: 8)
                Text(dictation.status).fontWeight(.semibold)
                Spacer()
                if Trigger.current == .keyboard { Text(Shortcut.name).foregroundStyle(.secondary) }
            }
            .padding(10)
            .accessibilityElement(children: .combine)
            if let problem = dictation.problem {
                Text(problem)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding([.horizontal, .bottom], 10)
            }
            if dictation.untypedText != nil { Button("Copy text") { dictation.copyUntypedText() } }
            if !dictation.canType { Button("Allow typing…") { dismiss(); Typing.askPermission() } }
            Divider().padding(.horizontal, 6)
            Button("Settings…") { dismiss(); openWindow.front(SettingsWindow.id) }
                .keyboardShortcut(",")
            Divider().padding(.horizontal, 6)
            Button("Quit") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        }
        .buttonStyle(RowButton())
        .font(.system(size: 13))
        .padding(8)
        .frame(width: 280)
    }

    private var dot: Color {
        switch dictation.state {
        case .listening, .recordingVoice: .red
        case .ready: dictation.problem == nil ? .green : .orange
        case .needsVoice, .failed: .orange
        default: .gray
        }
    }
}

private struct RowButton: ButtonStyle {
    @State private var isHovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(configuration.isPressed ? 0.14 : isHovered ? 0.08 : 0), in: .rect(cornerRadius: 6))
            .contentShape(.rect)
            .onHover { isHovered = $0 }
    }
}

extension Dictation {
    var status: String {
        switch state {
        case .loading: "Loading"
        case .needsVoice: "Set up your voice"
        case .ready: "Ready"
        case .startingMicrophone, .listening, .recordingVoice: "Listening"
        case .checkingVoice: "Checking"
        case .transcribing: "Typing"
        case .failed: "Not working"
        }
    }
}

extension OpenWindowAction {
    func front(_ id: String) {
        NSApp.activate()
        self(id: id)
    }
}
