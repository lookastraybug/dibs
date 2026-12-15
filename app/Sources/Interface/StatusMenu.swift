import AppKit

/// The menu under the menu bar icon. What it offers depends on what Dibs can do right now.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let dictation: Dictation
    private let preferences: Preferences
    private let openSettings: () -> Void, openSetup: () -> Void, tryIt: () -> Void
    let menu = NSMenu()

    init(dictation: Dictation, preferences: Preferences, openSettings: @escaping () -> Void, openSetup: @escaping () -> Void, tryIt: @escaping () -> Void) {
        self.dictation = dictation
        self.preferences = preferences
        self.openSettings = openSettings
        self.openSetup = openSetup
        self.tryIt = tryIt
        super.init()
        menu.autoenablesItems = false
        menu.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let key = preferences.keys.first { !$0.letter.isEmpty }
        let letter = key?.letter ?? "", modifiers = key?.flags ?? []
        switch dictation.state {
        case .ready:
            if let problem = dictation.problem { add(problem) }
            add("Start Dictation", key: letter, with: modifiers) { [dictation] in dictation.toggle() }
            if !dictation.hasTried { add("Try Dibs…", action: tryIt) }
        case .startingMicrophone, .listening: add("Stop Dictation", key: letter, with: modifiers) { [dictation] in dictation.toggle() }
        case .transcribing: add("Typing…")
        case .loading: add("Loading…")
        case .needsModels:
            if let progress = dictation.download.progress {
                add("Downloading speech models… \(progress.formatted(.percent.precision(.fractionLength(0))))")
            } else if let problem = dictation.problem {
                add(problem)
                add("Try Again") { [dictation] in Task { await dictation.getModels() } }
            } else {
                add("Set Up Dibs…", action: openSetup)
            }
        case .needsVoice, .recordingVoice, .checkingVoice: add("Set Up My Voice…", action: openSetup)
        case .failed:
            add("Could not load the speech models")
            add("Try Again") { [dictation] in Task { await dictation.load() } }
        }
        if !dictation.canType { add("Allow Typing…") { Typing.askPermission() } }
        if dictation.lastText != nil { add("Copy Last Text") { [dictation] in dictation.copyLastText() } }
        menu.addItem(.separator())
        if let updates = Updates.shared {
            if let update = updates.waiting {
                add("Update to Dibs \(update.displayVersionString)…") { updates.check() }
            } else if updates.canCheck {
                add("Check for Updates…") { updates.check() }
            } else {
                add("Check for Updates…")
            }
        }
        add("Report a Problem…") { NSWorkspace.shared.open(URL(string: "https://github.com/lookastraybug/dibs/issues")!) }
        add("About Dibs", action: Credits.show)
        add("Settings…", key: ",", action: openSettings)
        add("Quit Dibs", key: "q") { NSApp.terminate(nil) }
    }

    /// Without an action it only says something.
    private func add(_ title: String, key: String = "", with modifiers: NSEvent.ModifierFlags = .command, action: (() -> Void)? = nil) {
        let item = NSMenuItem(title: title, action: #selector(choose), keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        item.representedObject = action
        item.isEnabled = action != nil
        menu.addItem(item)
    }

    @objc private func choose(_ item: NSMenuItem) { (item.representedObject as? () -> Void)?() }
}

extension Dictation {
    var status: String {
        switch state {
        case .needsModels: download.progress == nil ? "Download needed" : "Downloading"
        case .loading: "Loading"
        case .needsVoice: "Set up your voice"
        case .ready: "Ready"
        case .startingMicrophone, .listening, .recordingVoice: "Listening"
        case .checkingVoice: "Checking"
        case .transcribing: "Typing"
        case .failed: "Not working"
        }
    }

    /// The menu bar icon. The ones that end in Template take the color of the menu bar.
    var icon: String {
        switch state {
        case .needsModels where download.progress != nil: "DibsMenuDownloadTemplate"
        case .needsModels, .needsVoice: "DibsMenuOffTemplate"
        case .failed: "DibsMenuProblemTemplate"
        case .startingMicrophone, .listening, .recordingVoice: "DibsMenuListening"
        case .loading, .checkingVoice, .transcribing: "DibsMenuBusyTemplate"
        case .ready where !canType: "DibsMenuOffTemplate"
        case .ready: problem == nil ? "DibsMenuReadyTemplate" : "DibsMenuProblemTemplate"
        }
    }
}
