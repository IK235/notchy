import AppKit
import SwiftUI

@MainActor
final class OnboardingController {
    private var window: NSWindow?
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    func showIfNeeded() {
        guard !AppSettings.hasCompletedOnboarding else { return }
        present()
    }

    func show() {
        present()
    }

    private func present() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let content = OnboardingView(onComplete: { [weak self] in
            AppSettings.hasCompletedOnboarding = true
            self?.window?.close()
            self?.window = nil
        })
        .environmentObject(appState)

        let hosting = NSHostingController(rootView: content)
        let panel = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 520),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = "Välkommen till Notchy"
        panel.contentViewController = hosting
        panel.isReleasedWhenClosed = false
        panel.center()
        panel.level = .floating
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = panel
    }
}
