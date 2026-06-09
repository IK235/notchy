import AppKit
import ApplicationServices

/// Upptäcker om användaren skriver i ett textfält — lokalt eller i andra appar.
enum TextInputDetector {
    static func isActive() -> Bool {
        isActiveInNotchy() || isActiveGlobally()
    }

    static func isActiveInNotchy() -> Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        if responder is NSTextView || responder is NSTextField { return true }
        if let view = responder as? NSView {
            if view is NSTextView || view is NSTextField { return true }
            var ancestor: NSView? = view.superview
            while let current = ancestor {
                if current is NSTextView || current is NSTextField { return true }
                ancestor = current.superview
            }
        }
        return false
    }

    static func isActiveGlobally() -> Bool {
        guard AXIsProcessTrusted() else { return false }

        let systemWide = AXUIElementCreateSystemWide()
        var focused: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            systemWide,
            kAXFocusedUIElementAttribute as CFString,
            &focused
        ) == .success, let focused else {
            return false
        }

        let element = focused as! AXUIElement
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success,
              let roleString = role as? String else {
            return false
        }

        let textRoles: Set<String> = [
            kAXTextFieldRole as String,
            kAXTextAreaRole as String,
            "AXComboBox",
            "AXSearchField",
            "AXWebArea",
        ]
        if textRoles.contains(roleString) { return true }

        var editable: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, "AXEditable" as CFString, &editable) == .success,
           let isEditable = editable as? Bool, isEditable {
            return true
        }

        return false
    }
}
