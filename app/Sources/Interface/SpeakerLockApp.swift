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
        let interface = Interface(dictation: dictation, preferences: preferences)

        // app/check.sh and app/rehearse.sh pass recordings in place of the microphone.
        func files(_ key: String) -> [URL]? {
            settings.string(forKey: key)?.split(separator: ",").map { URL(fileURLWithPath: String($0)) }
        }
        let enrollment = files("enroll")?.first
        if let clips = files("check") {
            Task {
                await dictation.load()
                do {
                    try await dictation.check(clips, enrollment: enrollment)
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else if let clips = files("rehearse") {
            Task {
                do {
                    try await Rehearsal.run(clips, enrollment: enrollment, dictation: dictation, preferences: preferences, interface: interface)
                } catch { print("failed: \(error)") }
                exit(0)
            }
        } else {
            interface.listenForTriggers()
            Task { await dictation.load() }
            Task { await dictation.watchPermission() }
        }
        withExtendedLifetime(interface) { app.run() }
    }
}
