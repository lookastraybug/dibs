import AppKit
import os

/// Whether the pointer is over a place to type, read through Accessibility. Apps that say nothing count as no.
nonisolated enum TextUnderPointer {
    private static let log = Logger(subsystem: "com.lookastraybug.dibs", category: "trackpad")
    private static let roles: Set<String> = [kAXTextFieldRole, kAXTextAreaRole, kAXComboBoxRole, "AXSearchField"]

    /// `point` is in screen coordinates as AppKit gives them, from the bottom left.
    @concurrent static func isText(at point: CGPoint, screenHeight: CGFloat) async -> Bool {
        // Accessibility counts from the top left.
        isText(atTop: CGPoint(x: point.x, y: screenHeight - point.y), in: AXUIElementCreateSystemWide())
    }

    /// `root` is the whole screen, or one app when testing, so its windows count even when others cover them.
    static func isText(atTop point: CGPoint, in root: AXUIElement) -> Bool {
        AXUIElementSetMessagingTimeout(root, 0.3)
        var found: AXUIElement?
        let answer = AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &found)
        guard answer == .success, var element = found else {
            log.notice("the app under the pointer says nothing: \(answer.rawValue)")
            return false
        }
        var app: pid_t = 0
        AXUIElementGetPid(element, &app)
        // Pages often report the words or a line inside a field, so look a few levels up.
        let role = value(kAXRoleAttribute, of: element) as? String ?? "none"
        for _ in 0..<5 {
            if isEditable(element) { return true }
            guard let parent = value(kAXParentAttribute, of: element), CFGetTypeID(parent) == AXUIElementGetTypeID() else { break }
            element = parent as! AXUIElement
        }
        // Some apps only describe the field with the text cursor.
        let application = AXUIElementCreateApplication(app)
        AXUIElementSetMessagingTimeout(application, 0.15)
        guard let focused = value(kAXFocusedUIElementAttribute, of: application), CFGetTypeID(focused) == AXUIElementGetTypeID() else {
            log.notice("not a text field: \(role, privacy: .public)")
            return false
        }
        let field = focused as! AXUIElement
        let isText = isEditable(field) && frame(of: field)?.contains(point) == true
        if !isText { log.notice("not a text field: \(role, privacy: .public)") }
        return isText
    }

    /// What made each level count or not, for tests.
    static func explain(atTop point: CGPoint, in root: AXUIElement) -> String {
        var found: AXUIElement?
        guard AXUIElementCopyElementAtPosition(root, Float(point.x), Float(point.y), &found) == .success, var element = found else { return "nothing" }
        var steps: [String] = []
        for _ in 0..<5 {
            let role = value(kAXRoleAttribute, of: element) as? String ?? "?"
            var settable: DarwinBoolean = false
            AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &settable)
            steps.append("\(role) editable:\(isEditable(element)) ancestor:\(value("AXEditableAncestor", of: element) != nil) settable:\(settable.boolValue) string:\(value(kAXValueAttribute, of: element) is String)")
            guard let parent = value(kAXParentAttribute, of: element), CFGetTypeID(parent) == AXUIElementGetTypeID() else { break }
            element = parent as! AXUIElement
        }
        return steps.joined(separator: " > ")
    }

    private static func isEditable(_ element: AXUIElement) -> Bool {
        if value(kAXSubroleAttribute, of: element) as? String == kAXSecureTextFieldSubrole { return false }  // Passwords.
        if let role = value(kAXRoleAttribute, of: element) as? String, roles.contains(role) { return true }
        // Editable web content. Whether the value can be changed says nothing, since Chrome says yes for everything.
        return value("AXEditableAncestor", of: element) != nil
    }

    private static func frame(of element: AXUIElement) -> CGRect? {
        var origin = CGPoint.zero, size = CGSize.zero
        guard let place = value(kAXPositionAttribute, of: element), let extent = value(kAXSizeAttribute, of: element),
            AXValueGetValue(place as! AXValue, .cgPoint, &origin), AXValueGetValue(extent as! AXValue, .cgSize, &size)
        else { return nil }
        return CGRect(origin: origin, size: size)
    }

    private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}
