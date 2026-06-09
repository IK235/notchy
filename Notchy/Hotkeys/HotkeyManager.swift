import AppKit
import Carbon
import Combine

@MainActor
final class HotkeyManager: ObservableObject {
    @Published private(set) var bindings: [NotchMode: HotkeyBinding] = [:]

    private var appState: AppState?
    private var hotKeyRefs: [UInt32: EventHotKeyRef?] = [:]
    private var eventHandler: EventHandlerRef?
    private var cancellables = Set<AnyCancellable>()
    private static let storageKey = "notchy.hotkey.bindings"

    func configure(appState: AppState) {
        self.appState = appState
        loadBindings()
        installHandler()
        registerAll()

        appState.preferences.$enabledModes
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.registerAll() }
            .store(in: &cancellables)
    }

    func binding(for mode: NotchMode) -> HotkeyBinding {
        bindings[mode] ?? Self.defaultBinding(for: mode)
    }

    func setBinding(_ binding: HotkeyBinding, for mode: NotchMode) {
        bindings[mode] = binding
        persist()
        registerAll()
    }

    func resetToDefaults() {
        bindings = [:]
        persist()
        registerAll()
    }

    static func defaultBinding(for mode: NotchMode) -> HotkeyBinding {
        guard let index = NotchMode.allCases.firstIndex(of: mode) else {
            return .default(for: 0)
        }
        return .default(for: index)
    }

    private func loadBindings() {
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode([String: HotkeyBinding].self, from: data) else {
            bindings = [:]
            return
        }
        bindings = decoded.compactMapKeys { NotchMode(rawValue: $0) }
    }

    private func persist() {
        let encoded = bindings.mapKeys { $0.rawValue }
        if let data = try? JSONEncoder().encode(encoded) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func installHandler() {
        guard eventHandler == nil else { return }

        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let pointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let userData, let event else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            Task { @MainActor in
                manager.handleHotkey(id: hotKeyID.id)
            }
            return noErr
        }, 1, &spec, pointer, &eventHandler)
    }

    private func handleHotkey(id: UInt32) {
        guard !isTextInputActive() else { return }
        guard let mode = NotchMode.allCases.first(where: { $0.hotkeyID == id }),
              appState?.preferences.isEnabled(mode) == true else { return }
        appState?.selectMode(mode)
    }

    private func isTextInputActive() -> Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        if responder is NSTextView || responder is NSTextField { return true }
        if let view = responder as? NSView,
           view.superview is NSTextView || view.superview is NSTextField {
            return true
        }
        return false
    }

    private func registerAll() {
        unregisterAll()
        for mode in appState?.preferences.enabledModesOrdered ?? [] {
            let binding = binding(for: mode)
            var ref: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: OSType(0x4E544359), id: mode.hotkeyID)
            RegisterEventHotKey(
                binding.keyCode,
                binding.carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &ref
            )
            hotKeyRefs[mode.hotkeyID] = ref
        }
    }

    func stop() {
        unregisterAll()
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    private func unregisterAll() {
        for (_, ref) in hotKeyRefs {
            if let ref { UnregisterEventHotKey(ref) }
        }
        hotKeyRefs.removeAll()
    }
}

private extension NotchMode {
    var hotkeyID: UInt32 {
        UInt32(NotchMode.allCases.firstIndex(of: self) ?? 0) + 1
    }
}

private extension Dictionary {
    func mapKeys<T: Hashable>(_ transform: (Key) -> T) -> [T: Value] {
        Dictionary<T, Value>(uniqueKeysWithValues: map { (transform($0.key), $0.value) })
    }

    func compactMapKeys<T: Hashable>(_ transform: (Key) throws -> T?) rethrows -> [T: Value] {
        try reduce(into: [T: Value]()) { result, pair in
            if let key = try transform(pair.key) {
                result[key] = pair.value
            }
        }
    }
}
