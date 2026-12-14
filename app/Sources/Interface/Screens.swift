import SwiftUI

/// Takes pictures of Dibs' own windows, in light and dark. They have to be on screen, since macOS draws glass only there.
enum Screens {
    private typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?

    static func save(to folder: URL, dictation: Dictation, preferences: Preferences) async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // In front, the windows look like they do in use. Otherwise they stay behind the desktop picture, out of the way.
        let isInFront = UserDefaults.standard.bool(forKey: "inFront")
        let level = isInFront ? NSWindow.Level.floating : NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)) - 1)
        if isInFront { NSApp.activate(ignoringOtherApps: true) }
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
                if isInFront { window.makeKeyAndOrderFront(nil) } else { window.orderFrontRegardless() }
                try await Task.sleep(for: .seconds(0.8))
                try picture(of: [window, back], area: window.frame.insetBy(dx: -30, dy: -30))?
                    .write(to: folder.appending(path: "\(preferences.theme)-\(title)-\(name).png"))
                window.orderOut(nil)
            }
            dictation.pretend(.ready)
            for (title, isOpen) in [("settings", false), ("settings-advanced", true)] {
                UserDefaults.standard.set(isOpen, forKey: "showsAdvanced")
                try await shoot(title, NSWindow(title: "Dibs Settings", SettingsView(dictation: dictation, preferences: preferences) {}))
            }
            for (title, state, words) in [("setup-models", Dictation.State.needsModels, 0), ("setup-voice", .recordingVoice, 18), ("setup-typing", .ready, 0)] {
                dictation.pretend(state, wordsRead: words)
                let window = NSWindow(title: "Set Up Dibs", SetupView(setup: setup, preferences: preferences))
                window.subtitle = "\(setup.step.rawValue) of 3"
                try await shoot(title, window)
            }
            let long = "Next would be to close the open window and check whether they are ok with being recorded while you both prompt your agents."
            for (title, content, text) in [("pill", Bubble.Content.pill, ""), ("pill-live", .pill, long), ("notice", .notice("Did not recognize your voice."), "")] {
                dictation.pretend(.listening, level: 0.8, liveText: text)
                bubble.content = content
                let panel = BubblePanel(bubble: bubble, dictation: dictation, preferences: preferences).panel
                panel.setContentSize(CGSize(width: 640, height: 160))
                try await shoot(title, panel)
            }
            try await shoot("menu-bar", menuBar())
            back.close()
        }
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
