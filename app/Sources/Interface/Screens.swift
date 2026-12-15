import SwiftUI

/// Takes pictures of Dibs' own windows, in light and dark. They have to be on screen, since macOS draws glass only there.
enum Screens {
    private typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?

    static func save(to folder: URL, dictation: Dictation, preferences: Preferences) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Behind the desktop picture, out of the way.
        let level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        let bubble = Bubble(), setup = Setup(dictation: dictation)
        for (name, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            NSApp.appearance = NSAppearance(named: look)
            let back = backdrop()
            back.level = level
            back.orderFrontRegardless()
            func shoot(_ title: String, _ window: NSWindow) async throws {
                if window.styleMask.contains(.titled) { window.dress(in: preferences.theme) }
                window.level = level
                window.center()
                window.orderFrontRegardless()
                try await Task.sleep(for: .seconds(0.8))
                try picture(of: [window, back], area: window.frame.insetBy(dx: -30, dy: -30))?
                    .write(to: folder.appending(path: "\(preferences.theme)-\(title)-\(name).png"))
                window.orderOut(nil)
            }
            dictation.pretend(.ready)
            let settings = SettingsWindow(dictation: dictation, preferences: preferences, login: LoginItem()) {}
            try await shoot("settings", settings)
            NotificationCenter.default.post(name: .showAbout, object: true)
            try await shoot("about", settings)
            NotificationCenter.default.post(name: .showAbout, object: false)
            for (title, trigger, display) in [("settings-fn", Trigger.fn, Display.glow), ("settings-keys", .custom, .pill), ("settings-trackpad", .trackpad, .icon)] {
                preferences.customKey = TalkKey(code: 61, modifiers: 0)
                (preferences.trigger, preferences.display) = (trigger, display)
                try await shoot(title, settings)
            }
            (preferences.trigger, preferences.display) = (.keyboard, .pill)
            let denied = "No access to the microphone. Allow it in System Settings > Privacy & Security > Microphone."
            let steps: [(String, Setup.Step, Dictation.State, Double?, Int, String?)] = [
                ("01-welcome", .welcome, .needsModels, nil, 0, nil), ("02-download", .download, .needsModels, nil, 0, nil),
                ("03-downloading", .download, .needsModels, 0.12, 0, nil), ("04-shortcut", .shortcut, .needsModels, 0.2, 0, nil),
                ("05-talk-mode", .talking, .needsModels, 0.27, 0, nil), ("06-indicator", .indicator, .needsModels, 0.35, 0, nil),
                ("07-voice", .voice, .needsVoice, 0.5, 0, nil), ("08-voice-reading", .voice, .recordingVoice, 0.58, 18, nil),
                ("09-allow-typing", .tryIt, .needsModels, 0.71, 0, nil), ("10-finishing-download", .tryIt, .needsModels, 0.86, 0, nil),
                ("11-try", .tryIt, .ready, nil, 0, nil), ("12-try-heard", .tryIt, .ready, nil, 0, nil),
                ("13-download-failed", .download, .needsModels, nil, 0, "The download stopped. Check the internet connection."),
                ("14-microphone-refused", .voice, .needsVoice, nil, 0, denied), ("15-shortcut-keys", .shortcut, .needsModels, 0.2, 0, nil),
                ("16-voice-done", .voice, .needsModels, 0.6, 0, nil), ("17-voice-waiting", .voice, .needsModels, 0.2, 0, nil),
                ("18-voice-countdown", .voice, .recordingVoice, 0.5, 0, nil),
            ]
            for (title, step, state, progress, words, problem) in steps {
                dictation.pretend(state, level: title.hasSuffix("reading") ? 0.7 : 0, wordsRead: words, problem: problem, listening: !title.hasSuffix("waiting"))
                dictation.download.pretend(progress)
                dictation.pretend(canType: !title.hasSuffix("allow-typing"), lastText: title.hasSuffix("heard") ? "Let's move the standup to Thursday." : nil)
                preferences.trigger = title.hasSuffix("keys") ? .custom : .keyboard
                setup.pretend(voiceDone: title.hasSuffix("voice-done"))
                setup.step = step
                VoiceStep.pictureCount = title.hasSuffix("countdown") ? 3 : nil
                if step == .talking {  // Its keys move in turns of 3 seconds. The picture catches them at work.
                    let turn = (Date.now.timeIntervalSinceReferenceDate + 0.8).truncatingRemainder(dividingBy: 3)
                    try await Task.sleep(for: .seconds(turn < 0.4 ? 0.4 - turn : 3.4 - turn))
                }
                let window = NSWindow(title: "Set Up Dibs", SetupView(setup: setup, preferences: preferences).environment(\.controlActiveState, .key))
                try await shoot("setup-\(title)", window)
            }
            dictation.download.pretend(nil)
            let long = "Next would be to close the open window and check whether they are ok with being recorded while you both prompt your agents."
            for (title, content, text) in [("status", Bubble.Content.notice("Heard nothing.", label: nil), ""), ("pill", Bubble.Content.pill, ""), ("pill-live", .pill, long), ("notice", .notice("Did not recognize your voice.", label: Remedy.setUpVoice.label), "")] {
                dictation.pretend(.listening, level: 0.8, liveText: text)
                bubble.content = content
                let panel = BubblePanel(bubble: bubble, dictation: dictation, preferences: preferences).panel
                panel.setContentSize(CGSize(width: 640, height: 160))
                try await shoot(title, panel)
            }
            try await shoot("menu-bar", menuBar())
            try await shoot("gel", gels(theme: preferences.theme))
            back.close()
        }
    }

    /// The gel beside the pointer: filling up, full, and after a problem.
    private static func gels(theme: Theme) -> NSWindow {
        let window = NSPanel.overlay()
        window.contentView = NSHostingView(rootView: HStack(spacing: 4) {
            // Holding, listening quietly and loudly, letting go, and a problem.
            PointerMark(fill: 0.2)
            PointerMark(fill: 0.7)
            PointerMark(fill: 1, level: 0.1)
            PointerMark(fill: 1, level: 0.9)
            PointerMark(fill: 1).scaleEffect(0.6).opacity(0.4)
            PointerMark(fill: 1, isGrey: true)
        }
        .padding(24).themed(theme))
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        return window
    }

    /// Every menu bar icon, the way the menu bar draws them.
    private static func menuBar() -> NSWindow {
        let names = ["Ready", "Listening", "Busy", "Download", "Off", "Problem"].map { $0 == "Listening" ? "DibsMenuListening" : "DibsMenu\($0)Template" }
        let window = NSPanel.overlay()
        window.contentView = NSHostingView(rootView: HStack(spacing: 18) {
            ForEach(names, id: \.self) { name in
                if let icon = NSImage(named: name) { Image(nsImage: icon) } else { Text(name) }
            }
        }
        .padding(.horizontal, 20).frame(height: 30).background(.background))
        window.setContentSize(window.contentView?.fittingSize ?? .zero)
        return window
    }

    /// Something for the glass to bend.
    private static func backdrop() -> NSWindow {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1200, height: 900), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: ZStack {
            LinearGradient(colors: [.teal.opacity(0.5), .indigo.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(0..<30, id: \.self) { _ in Text(Dictation.script).lineLimit(1) }
            }
        }.background(.background))
        window.center()
        return window
    }

    /// Only windows of this app, which needs no permission.
    private static func picture(of windows: [NSWindow], area: CGRect) throws -> Data? {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImageFromArray") else { return nil }
        let numbers = windows.map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
        guard let list = numbers.withUnsafeBufferPointer({ CFArrayCreate(nil, UnsafeMutablePointer(mutating: $0.baseAddress), $0.count, nil) })
        else { return nil }
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let flipped = CGRect(x: area.minX, y: top - area.maxY, width: area.width, height: area.height)
        guard let image = unsafeBitCast(symbol, to: Capture.self)(flipped, list, 0)?.takeRetainedValue() else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }
}
