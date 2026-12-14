import AppKit

/// Finds the text cursor of the app in front. Needs the same permission as typing, and not every app answers.
enum Caret {
    /// In screen coordinates, with the origin at the bottom left.
    static func frame() -> CGRect? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.2)
        guard let focused = value(kAXFocusedUIElementAttribute, of: system),
            CFGetTypeID(focused) == AXUIElementGetTypeID()
        else { return nil }
        let field = focused as! AXUIElement
        AXUIElementSetMessagingTimeout(field, 0.2)
        guard let range = value(kAXSelectedTextRangeAttribute, of: field) else { return nil }
        var bounds: CFTypeRef?
        var frame = CGRect.zero
        guard AXUIElementCopyParameterizedAttributeValue(
            field, kAXBoundsForRangeParameterizedAttribute as CFString, range, &bounds) == .success,
            let bounds, CFGetTypeID(bounds) == AXValueGetTypeID(),
            AXValueGetValue(bounds as! AXValue, .cgRect, &frame),
            (8...200).contains(frame.height), let top = NSScreen.screens.first?.frame.maxY
        else { return nil }
        // After selected text, the cursor sits at its end.
        let caret = CGRect(x: frame.maxX, y: top - frame.maxY, width: 0, height: frame.height)
        return NSScreen.screens.contains { $0.frame.contains(caret.origin) } ? caret : nil
    }

    private static func value(_ attribute: String, of element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}
