import SwiftUI

@main
struct SpeakerLockApp: App {
    @State private var dictation: Dictation
    @State private var overlay: Overlay

    init() {
        signal(SIGPIPE, SIG_IGN)  // Writing to a stopped speech engine should throw, not quit the app.
        let settings = UserDefaults.standard
        let path = settings.string(forKey: "project") ?? Bundle.main.object(forInfoDictionaryKey: "ProjectFolder") as? String
        let project = URL(fileURLWithPath: path ?? FileManager.default.currentDirectoryPath, isDirectory: true)
        let folder = project.appending(path: settings.string(forKey: "folder") ?? "recordings/live")
        let dictation = Dictation(project: project, folder: folder)
        _dictation = State(initialValue: dictation)
        _overlay = State(initialValue: Overlay(dictation: dictation))

        // app/check.sh passes recordings in place of the microphone.
        if let clips = settings.string(forKey: "check") {
            Task {
                await dictation.load()
                do {
                    try await dictation.check(
                        clips.split(separator: ",").map { URL(fileURLWithPath: String($0)) },
                        enrollment: settings.string(forKey: "enroll").map { URL(fileURLWithPath: $0) })
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else {
            // The shortcut keeps working when the trackpad is chosen.
            Shortcut.register { dictation.toggle() }
            TrackpadPress.handle { $0 == .began ? dictation.hold() : dictation.release() }
            Task { await dictation.load() }
            Task { await dictation.watchPermission() }
        }
    }

    var body: some Scene {
        MenuBarExtra {
            Popover(dictation: dictation)
        } label: {
            MenuBarIcon(dictation: dictation, overlay: overlay)
        }
        .menuBarExtraStyle(.window)
        Window("Read this aloud, alone", id: VoiceWindow.id) { VoiceWindow(dictation: dictation) }
            .fixedPanel()
        Window("Settings", id: SettingsWindow.id) { SettingsWindow(dictation: dictation) }
            .fixedPanel()
    }
}

private extension Scene {
    /// Sized by its content, and closed until asked for.
    func fixedPanel() -> some Scene {
        windowResizability(.contentSize).defaultLaunchBehavior(.suppressed).restorationBehavior(.disabled)
    }
}
