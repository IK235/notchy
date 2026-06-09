import AppKit
import ApplicationServices
import Carbon

/// Globala kortkommandon via CGEvent tap (kräver Tillgänglighet).
@MainActor
final class GlobalHotkeyManager {
    private static var didPromptAccessibility = false

    private weak var appState: AppState?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    func configure(appState: AppState) {
        self.appState = appState
        syncEnabled(appState.preferences.globalHotkeysEnabled)
    }

    func syncEnabled(_ enabled: Bool) {
        if enabled {
            installTap()
        } else {
            removeTap()
        }
    }

    func stop() {
        removeTap()
    }

    private func installTap() {
        guard eventTap == nil else { return }

        if !AXIsProcessTrusted() {
            promptAccessibility()
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard type == .keyDown, let userInfo else {
                    return Unmanaged.passUnretained(event)
                }
                let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userInfo).takeUnretainedValue()
                if manager.handle(event) {
                    return nil
                }
                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else { return }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func removeTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    private func handle(_ event: CGEvent) -> Bool {
        guard let appState else { return false }
        guard !TextInputDetector.isActive() else { return false }

        let flags = event.flags
        // Lägesbyten kräver alltid ⌘ — rena siffror ska kunna skrivas i dokument.
        guard flags.contains(.maskCommand) else { return false }

        let keyCode = UInt32(event.getIntegerValueField(.keyboardEventKeycode))
        let carbonFlags = carbonModifiers(from: flags)

        for mode in appState.preferences.enabledModesOrdered {
            let binding = appState.hotkeyManager.binding(for: mode)
            if binding.keyCode == keyCode && binding.carbonModifiers == carbonFlags {
                appState.selectMode(mode)
                return true
            }
        }
        return false
    }

    private func carbonModifiers(from flags: CGEventFlags) -> UInt32 {
        var carbon: UInt32 = 0
        if flags.contains(.maskCommand) { carbon |= UInt32(cmdKey) }
        if flags.contains(.maskShift) { carbon |= UInt32(shiftKey) }
        if flags.contains(.maskAlternate) { carbon |= UInt32(optionKey) }
        if flags.contains(.maskControl) { carbon |= UInt32(controlKey) }
        return carbon
    }

    private func promptAccessibility() {
        guard !AXIsProcessTrusted() else { return }
        guard !Self.didPromptAccessibility else { return }
        Self.didPromptAccessibility = true
        let promptKey = "AXTrustedCheckOptionPrompt" as CFString
        let options = [promptKey: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }
}
