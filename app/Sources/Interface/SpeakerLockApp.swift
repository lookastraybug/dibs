import AppKit

@main
enum SpeakerLockApp {
    static func main() {
        signal(SIGPIPE, SIG_IGN)  // Writing to a stopped speech engine should throw, not quit the app.
        let settings = UserDefaults.standard
        let path = settings.string(forKey: "project") ?? Bundle.main.object(forInfoDictionaryKey: "ProjectFolder") as? String
        let project = URL(fileURLWithPath: path ?? FileManager.default.currentDirectoryPath, isDirectory: true)
        let folder = project.appending(path: settings.string(forKey: "folder") ?? "recordings/live")
        let dictation = Dictation(project: project, folder: folder)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let preferences = Preferences()
        // Only for real use and rehearsals. A second icon in the menu bar is easy to quit by mistake.
        var interface: Interface?
        func showInterface() -> Interface {
            let shown = Interface(dictation: dictation, preferences: preferences)
            interface = shown
            return shown
        }

        // The test copy gets recordings in place of the microphone.
        func files(_ key: String) -> [URL]? {
            settings.string(forKey: key)?.split(separator: ",").map { URL(fileURLWithPath: String($0)) }
        }
        let enrollment = files("enroll")?.first
        if let clips = files("check") {
            dictation.showsLiveText = preferences.textAppears == .live
            dictation.tellsVoicesApart = preferences.display == .glow
            Task {
                await dictation.load()
                do {
                    try await dictation.check(clips, enrollment: enrollment)
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if let clips = files("readAloud") {
            Task {
                await dictation.load()
                for clip in clips { print(clip.lastPathComponent, await dictation.rehearseVoice(clip), dictation.problem ?? "") }
                exit(0)
            }
        } else if let clips = files("rehearse") {
            let interface = showInterface()
            Task {
                do {
                    try await Rehearsal.run(clips, enrollment: enrollment, dictation: dictation, preferences: preferences, interface: interface)
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if settings.bool(forKey: "glow") {
            Task {
                await Rehearsal.showGlow()
                exit(0)
            }
        } else if Bundle.main.bundleIdentifier?.hasSuffix(".test") == true {
            print("This copy is for testing. Use app/check.sh or app/rehearse.sh.")  // Never takes over the real shortcut.
            return
        } else {
            showInterface().listenForTriggers()
            Task { await dictation.load() }
            Task { await dictation.watchPermission() }
        }
        withExtendedLifetime(interface) { app.run() }
    }
}
