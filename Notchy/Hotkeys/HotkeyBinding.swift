import AppKit
import Carbon

struct HotkeyBinding: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let defaultKeyCodes: [UInt32] = [18, 19, 20, 21, 23, 22, 26, 28, 25]

    static func `default`(for index: Int) -> HotkeyBinding {
        let code = defaultKeyCodes[min(index, defaultKeyCodes.count - 1)]
        return HotkeyBinding(keyCode: code, modifiers: UInt32(cmdKey))
    }

    var displayString: String {
        var parts: [String] = []
        let flags = NSEvent.ModifierFlags(rawValue: UInt(modifiers))
        if flags.contains(.control) { parts.append("⌃") }
        if flags.contains(.option) { parts.append("⌥") }
        if flags.contains(.shift) { parts.append("⇧") }
        if flags.contains(.command) { parts.append("⌘") }
        parts.append(keyCodeToString(keyCode))
        return parts.joined()
    }

    var carbonModifiers: UInt32 {
        var carbon: UInt32 = 0
        let flags = NSEvent.ModifierFlags(rawValue: UInt(modifiers))
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        return carbon
    }

    static func from(event: NSEvent) -> HotkeyBinding? {
        guard let chars = event.charactersIgnoringModifiers, !chars.isEmpty else { return nil }
        let ignored: Set<UInt16> = [53, 36, 48, 76] // escape, return, tab, enter
        if ignored.contains(event.keyCode) { return nil }
        return HotkeyBinding(keyCode: UInt32(event.keyCode), modifiers: UInt32(event.modifierFlags.rawValue))
    }

    private func keyCodeToString(_ code: UInt32) -> String {
        let map: [UInt32: String] = [
            18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
            0: "A", 11: "B", 8: "C", 2: "D", 14: "E", 3: "F", 5: "G", 4: "H", 34: "I", 38: "J", 40: "K",
            37: "L", 46: "M", 45: "N", 31: "O", 35: "P", 12: "Q", 15: "R", 1: "S", 17: "T", 32: "U", 9: "V",
            13: "W", 7: "X", 16: "Y", 6: "Z",
            49: "Space", 24: "+", 27: "-", 33: "[", 30: "]",
        ]
        return map[code] ?? "Key\(code)"
    }
}
