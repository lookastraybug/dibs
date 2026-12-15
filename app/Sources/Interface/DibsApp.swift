import AppKit

@main
enum DibsApp {
    static func main() {
        let settings = UserDefaults.standard
        bringSettings(to: settings)
        let path = settings.string(forKey: "project") ?? Bundle.main.object(forInfoDictionaryKey: "ProjectFolder") as? String
        // Only the test copy has a project folder. Otherwise everything is where Mac apps keep their files.
        let project = path.map { URL(fileURLWithPath: $0, isDirectory: true) } ?? .applicationSupportDirectory.appending(path: "Dibs")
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
                    if settings.bool(forKey: "switches") {  // To the other model and back.
                        for precision in [Precision.full, .standard] {
                            await dictation.use(precision)
                            print(dictation.precision.label, dictation.state, dictation.problem ?? "no problem")
                            try await dictation.check(clips, enrollment: nil)
                        }
                    }
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if let clips = files("readAloud") {
            Task {
                await dictation.load()
                for clip in clips { print(clip.lastPathComponent, await dictation.rehearseVoice(clip), dictation.problem ?? "") }
                exit(0)
            }
        } else if settings.bool(forKey: "downloadAgain") {
            Task {
                await Rehearsal.downloadAgain(dictation)
                exit(0)
            }
        } else if settings.bool(forKey: "getModels") {
            Task {
                await Rehearsal.getModels(dictation)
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
        } else if let clip = files("click")?.first {
            let interface = showInterface()
            Task {
                do {
                    try await Rehearsal.click(through: clip, enrollment: enrollment, dictation: dictation, preferences: preferences, interface: interface)
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if let clip = files("typeLive")?.first {
            let interface = showInterface()
            Task {
                do { try await Rehearsal.typeLive(clip, enrollment: enrollment, dictation: dictation, preferences: preferences, interface: interface) } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if settings.bool(forKey: "settings") {
            let interface = showInterface()
            Task {
                do { try await Rehearsal.settings(dictation: dictation, preferences: preferences, interface: interface) } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if settings.bool(forKey: "menu") {
            let interface = showInterface()
            Task {
                try? await Task.sleep(for: .seconds(1))
                print((try? await interface.showWindows()) as Any)
                exit(0)
            }
        } else if let folder = files("screens")?.first {
            Task {
                do { try await Screens.save(to: folder, dictation: dictation, preferences: preferences) } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if settings.bool(forKey: "textFields") {
            Task {
                await Rehearsal.textFields()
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
            _ = Updates.shared  // Starts the daily check.
            Task { await dictation.load() }
            Task { await dictation.watchPermission() }
        }
        withExtendedLifetime(interface) { app.run() }
    }

    /// The app was called Speaker Lock before. Keeps what was chosen there, unless it is chosen here already.
    private static func bringSettings(to settings: UserDefaults) {
        guard Bundle.main.bundleIdentifier == "com.lookastraybug.dibs",
            let old = UserDefaults(suiteName: "com.lookastraybug.speaker-lock")
        else { return }
        for key in ["display", "trigger", "textAppears", "talking", "keepsAudio"] where settings.object(forKey: key) == nil {
            if let value = old.object(forKey: key) { settings.set(value, forKey: key) }
        }
    }
}
