import SwiftUI

/// One page that grows and shrinks smoothly with what it shows. The top edge stays where it is.
final class SettingsWindow: NSWindow {
    private var height: CGFloat = 0

    convenience init(dictation: Dictation, preferences: Preferences, login: LoginItem, setUpVoice: @escaping () -> Void) {
        self.init(contentRect: CGRect(x: 0, y: 0, width: 440, height: 520), styleMask: [.titled, .closable], backing: .buffered, defer: false)
        title = "Dibs Settings"
        titleVisibility = .hidden  // The name is in the page.
        isReleasedWhenClosed = false
        let host = NSHostingView(rootView: SettingsView(
            dictation: dictation, preferences: preferences, login: login, setUpVoice: setUpVoice
        ) { [weak self] height in
            self?.height = height
            self?.fit()
        })
        host.sizingOptions = []
        contentView = host
        host.layoutSubtreeIfNeeded()
        fit()
        center()
    }

    /// Opens on the settings next time, not on About.
    override func close() {
        NotificationCenter.default.post(name: .showAbout, object: false)
        super.close()
    }

    func fit() {
        guard height > 0 else { return }
        let total = height + frame.height - contentLayoutRect.height
        guard total != frame.height else { return }
        let new = CGRect(x: frame.minX, y: frame.maxY - total, width: frame.width, height: total)
        guard isVisible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return setFrame(new, display: true) }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.22
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            animator().setFrame(new, display: true)
        }
    }
}
