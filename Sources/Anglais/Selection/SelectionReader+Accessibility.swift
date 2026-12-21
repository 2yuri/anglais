import AppKit
import ApplicationServices

/// Thin wrappers over the accessibility API.
extension SelectionReader {
    static func value(_ element: AXUIElement) -> String? { copy(element, kAXValueAttribute) as? String }

    static func selectedText(_ element: AXUIElement) -> String? {
        copy(element, kAXSelectedTextAttribute) as? String
    }

    static func selectedRange(_ element: AXUIElement) -> CFRange? {
        guard let value = copy(element, kAXSelectedTextRangeAttribute), CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var range = CFRange()
        return AXValueGetValue(value as! AXValue, .cfRange, &range) && range.length > 0 ? range : nil
    }

    static func focusedElement(_ root: AXUIElement) -> AXUIElement? {
        guard let value = copy(root, kAXFocusedUIElementAttribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        let element = value as! AXUIElement
        AXUIElementSetMessagingTimeout(element, 0.25)
        return element
    }

    static func element(at point: CGPoint, in root: AXUIElement) -> AXUIElement? {
        guard let primary = NSScreen.screens.first else { return nil }
        var element: AXUIElement?
        return AXUIElementCopyElementAtPosition(root, Float(point.x), Float(primary.frame.height - point.y), &element) == .success ? element : nil
    }

    static func textPieces(of element: AXUIElement, depth: Int = 0) -> [AXUIElement] {
        if copy(element, kAXRoleAttribute) as? String == kAXStaticTextRole { return [element] }
        guard depth < 12, let children = copy(element, kAXChildrenAttribute) as? [AXUIElement] else { return [] }
        return children.flatMap { textPieces(of: $0, depth: depth + 1) }
    }

    /// The box of the last piece of text, for browsers that do not report where characters are.
    static func lastTextBox(in element: AXUIElement, depth: Int = 0) -> CGRect? {
        if copy(element, kAXRoleAttribute) as? String == kAXStaticTextRole,
           let text = value(element), !text.allSatisfy(\.isWhitespace) { return frame(of: element) }
        guard depth < 12, let children = copy(element, kAXChildrenAttribute) as? [AXUIElement] else { return nil }
        for child in children.reversed() { if let box = lastTextBox(in: child, depth: depth + 1) { return box } }
        return nil
    }

    static func frame(of element: AXUIElement) -> CGRect? {
        guard let position = copy(element, kAXPositionAttribute), CFGetTypeID(position) == AXValueGetTypeID(),
              let size = copy(element, kAXSizeAttribute), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(position as! AXValue, .cgPoint, &rect.origin), AXValueGetValue(size as! AXValue, .cgSize, &rect.size),
              rect.width > 0, rect.height > 0 else { return nil }
        return cocoa(rect)
    }

    static func bounds(of range: CFRange, in element: AXUIElement) -> CGRect? {
        var range = range
        var value: CFTypeRef?
        guard let parameter = AXValueCreate(.cfRange, &range),
              AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, parameter, &value) == .success,
              let value, CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(value as! AXValue, .cgRect, &rect), rect.height > 4, rect.width > 0 else { return nil }
        return cocoa(rect)
    }

    /// Accessibility measures down from the top of the primary screen; Cocoa measures up.
    private static func cocoa(_ rect: CGRect) -> CGRect? {
        guard let primary = NSScreen.screens.first else { return nil }
        return CGRect(x: rect.minX, y: primary.frame.height - rect.maxY, width: rect.width, height: rect.height)
    }

    static func isSettable(_ element: AXUIElement, _ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &settable) == .success && settable.boolValue
    }

    static func copy(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }
}
