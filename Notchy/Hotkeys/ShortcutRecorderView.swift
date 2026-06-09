import AppKit
import SwiftUI

struct ShortcutRecorderView: View {
    let mode: NotchMode
    @EnvironmentObject private var appState: AppState
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        HStack {
            Image(systemName: mode.icon)
                .foregroundStyle(mode.accentColor)
                .frame(width: 20)

            Text(mode.title)
                .frame(width: 110, alignment: .leading)

            Button(action: toggleRecording) {
                Text(isRecording ? "Tryck kortkommando…" : appState.hotkeyManager.binding(for: mode).displayString)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(minWidth: 100, alignment: .center)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(isRecording ? Color.accentColor.opacity(0.2) : Color.primary.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)

            Button("Standard") {
                appState.hotkeyManager.setBinding(HotkeyManager.defaultBinding(for: mode), for: mode)
            }
            .font(.caption)
        }
        .onDisappear { stopRecording() }
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.modifierFlags.contains(.command)
                || event.modifierFlags.contains(.option)
                || event.modifierFlags.contains(.control) {
                if let binding = HotkeyBinding.from(event: event) {
                    appState.hotkeyManager.setBinding(binding, for: mode)
                }
                stopRecording()
                return nil
            }
            return event
        }
    }

    private func stopRecording() {
        isRecording = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}

struct ShortcutsSettingsView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject private var preferences = UserPreferences.shared

    var body: some View {
        Form {
            Section {
                Text("Globala kortkommandon fungerar i hela macOS (kräver Tillgänglighet). Lokalt gäller de när Notchy har fokus. Standard: ⌘1–⌘8.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Section("Globala kortkommandon") {
                Toggle("Aktivera globalt (⌘1–⌘8 i hela systemet)", isOn: $preferences.globalHotkeysEnabled)
            }

            Section("Kortkommandon") {
                ForEach(appState.preferences.enabledModesOrdered) { mode in
                    ShortcutRecorderView(mode: mode)
                }
            }

            Section {
                Button("Återställ alla till standard (⌘1–⌘8)") {
                    appState.hotkeyManager.resetToDefaults()
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
