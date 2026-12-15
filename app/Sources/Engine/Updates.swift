import AppKit
import Sparkle

/// Looks for a new version once a day, in the appcast on GitHub Releases. Dibs has no Dock icon, so an update found
/// while you work waits in the menu instead of popping up. Sparkle checks the EdDSA signature before installing.
final class Updates: NSObject {
    /// Only the real app, and only a build that knows where to look and whose updates to trust.
    static let shared: Updates? = {
        let info = Bundle.main.infoDictionary ?? [:]
        guard Bundle.main.bundleIdentifier == "com.lookastraybug.dibs", info["SUFeedURL"] != nil, info["SUPublicEDKey"] != nil else { return nil }
        return Updates()
    }()

    private var controller: SPUStandardUpdaterController!
    /// A new version that was found without asking. The menu offers it until it is seen.
    private(set) var waiting: SUAppcastItem?

    private override init() {
        super.init()
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: self)
    }

    var canCheck: Bool { controller.updater.canCheckForUpdates }

    /// Also shows a waiting update.
    func check() { controller.checkForUpdates(nil) }
}

extension Updates: @preconcurrency SPUStandardUserDriverDelegate {
    var supportsGentleScheduledUpdateReminders: Bool { true }

    /// Sparkle shows it at once only when Dibs has just opened or is in front. Otherwise it waits in the menu.
    func standardUserDriverShouldHandleShowingScheduledUpdate(_ update: SUAppcastItem, andInImmediateFocus immediateFocus: Bool) -> Bool {
        immediateFocus
    }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem, state: SPUUserUpdateState) {
        if !handleShowingUpdate && !state.userInitiated { waiting = update }
    }

    func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) { waiting = nil }

    func standardUserDriverWillFinishUpdateSession() { waiting = nil }
}
