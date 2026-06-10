import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let appState = AppState()
    private var appStateCancellables = Set<AnyCancellable>()
    private var notchController: NotchWindowController?
    private var menuBarController: MenuBarController?
    private var floatingWidgetController: FloatingWidgetController?
    private var onboardingController: OnboardingController?
    private var settingsController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        notchController = NotchWindowController(appState: appState)
        notchController?.start()

        floatingWidgetController = FloatingWidgetController(appState: appState)
        floatingWidgetController?.start()

        menuBarController = MenuBarController(appState: appState)
        menuBarController?.setup()

        appState.hotkeyManager.configure(appState: appState)
        appState.globalHotkeyManager.configure(appState: appState)

        appState.preferences.$globalHotkeysEnabled
            .receive(on: DispatchQueue.main)
            .sink { [weak appState] enabled in
                appState?.globalHotkeyManager.syncEnabled(enabled)
            }
            .store(in: &appStateCancellables)

        Task {
            await appState.updateChecker.checkIfNeeded(preferences: appState.preferences)
        }

        onboardingController = OnboardingController(appState: appState)
        settingsController = SettingsWindowController(appState: appState)
        NotificationCenter.default.addObserver(
            forName: AppSettings.showOnboardingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                AppSettings.hasCompletedOnboarding = false
                self?.onboardingController?.show()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.onboardingController?.showIfNeeded()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.notchController?.bringToFront()
        }

        NotificationCenter.default.addObserver(
            forName: AppSettings.showSettingsNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.openSettings()
            }
        }
    }

    func openSettings() {
        settingsController?.show()
    }

    func applicationWillTerminate(_ notification: Notification) {
        notchController?.stop()
        floatingWidgetController?.stop()
        appState.stopAllServices()
    }
}
