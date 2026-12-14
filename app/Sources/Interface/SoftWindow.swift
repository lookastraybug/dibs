import SwiftUI

/// A window without the system's frame, so its content decides the shape and the shadow.
final class SoftWindow: NSPanel {
    /// Clear space around the content, for the shadow.
    static let margin: CGFloat = 44

    init(movable: Bool, @ViewBuilder content: (SoftWindow) -> some View) {
        super.init(
            contentRect: .zero, styleMask: movable ? [.borderless, .closable, .miniaturizable] : [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isFloatingPanel = !movable
        hidesOnDeactivate = false
        isMovableByWindowBackground = movable
        appearance = NSAppearance(named: .aqua)  // The look is light only.
        let host = NSHostingController(rootView: content(self).padding(Self.margin))
        host.sizingOptions = .preferredContentSize
        contentViewController = host
    }

    override var canBecomeKey: Bool { true }

    /// macOS moves windows down until they clear the menu bar, counting the empty space around the content too.
    override func constrainFrameRect(_ frame: NSRect, to screen: NSScreen?) -> NSRect {
        isFloatingPanel ? frame : super.constrainFrameRect(frame, to: screen)
    }

    func showInFront() {
        if !isVisible { center() }
        NSApp.activate()
        makeKeyAndOrderFront(nil)
    }
}

/// What every movable window shares: the dots, a title and the soft panel.
struct WindowPanel<Content: View>: View {
    let window: NSWindow?
    let title: String
    let width: CGFloat
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            ZStack {
                Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.quietText)
                WindowDots(window: window).frame(maxWidth: .infinity, alignment: .leading)
            }
            content
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 26)
        .frame(width: width)
        .pillow(Theme.panel, in: .rect(cornerRadius: 24), shadow: .black.opacity(0.14), radius: 16, y: 10)
    }
}
