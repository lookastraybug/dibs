import AppKit
import ServiceManagement
import os

/// Whether macOS opens Dibs at login. The system keeps the answer, and it can change in System Settings too.
@Observable
final class LoginItem {
    private(set) var isOn = SMAppService.mainApp.status == .enabled

    func refresh() { isOn = SMAppService.mainApp.status == .enabled }

    func set(_ new: Bool) {
        do {
            if new { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            Logger(subsystem: "com.lookastraybug.dibs", category: "login").error("\(error, privacy: .public)")
        }
        // Turned off in System Settings before. Only there can it be turned on again.
        if new, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        refresh()
    }

    /// Whether this launch was the one at login, and not a person opening the app. Only known while the launch finishes.
    static var isLaunching: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }
}
