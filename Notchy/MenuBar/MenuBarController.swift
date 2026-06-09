import AppKit
import Combine
import SwiftUI

@MainActor
final class MenuBarController {
    private let appState: AppState
    private var statusItem: NSStatusItem?
    private var cancellables = Set<AnyCancellable>()
    private var notchMenuItem: NSMenuItem?
    private var floatingMenuItem: NSMenuItem?

    init(appState: AppState) {
        self.appState = appState
    }

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem?.button else { return }

        if let image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "Notchy") {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            button.image = image.withSymbolConfiguration(config)
            button.image?.isTemplate = true
        }

        statusItem?.autosaveName = "NotchyStatusItem"

        updateTitle()
        buildMenu()

        appState.$activeMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)

        appState.mediaController.$nowPlaying
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateTitle() }
            .store(in: &cancellables)

        appState.$presentationMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] mode in
                self?.notchMenuItem?.state = mode == .notch ? .on : .off
                self?.floatingMenuItem?.state = mode == .floating ? .on : .off
            }
            .store(in: &cancellables)
    }

    private func updateTitle() {
        let title: String
        switch appState.activeMode {
        case .music:
            let np = appState.mediaController.nowPlaying
            title = np.source != .none ? "  \(np.title)" : ""
        case .notes:
            title = "  \(appState.notesStore.preview)"
        case .timer where appState.timerStore.isActive:
            title = "  \(appState.timerStore.displayTime)"
        case .calendar:
            title = appState.calendarStore.nextEvent.map { "  \($0.title)" } ?? ""
        case .weather:
            title = "  \(appState.weatherStore.weather.temperatureFormatted)"
        case .notifications:
            let count = appState.notificationStore.notifications.count
            title = count > 0 ? "  \(count) notiser" : ""
        case .football:
            title = appState.footballStore.headlineMatch.map { "  \($0.collapsedLine)" } ?? ""
        default:
            title = "  \(appState.activeMode.title)"
        }
        statusItem?.button?.title = title
    }

    private func buildMenu() {
        let menu = NSMenu()

        let presentationMenu = NSMenu()

        let notchItem = NSMenuItem(title: "Notch", action: #selector(selectNotch), keyEquivalent: "")
        notchItem.target = self
        notchItem.state = appState.presentationMode == .notch ? .on : .off
        notchMenuItem = notchItem
        presentationMenu.addItem(notchItem)

        let floatingItem = NSMenuItem(
            title: "Flytande panel",
            action: #selector(selectFloating),
            keyEquivalent: "w"
        )
        floatingItem.target = self
        floatingItem.keyEquivalentModifierMask = .command
        floatingItem.state = appState.presentationMode == .floating ? .on : .off
        floatingMenuItem = floatingItem
        presentationMenu.addItem(floatingItem)

        let presentationItem = NSMenuItem(title: "Visning", action: nil, keyEquivalent: "")
        presentationItem.submenu = presentationMenu
        menu.addItem(presentationItem)

        menu.addItem(.separator())

        let modesMenu = NSMenu()
        for mode in appState.preferences.enabledModesOrdered {
            let binding = appState.hotkeyManager.binding(for: mode)
            let item = NSMenuItem(title: mode.title, action: #selector(selectMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.image = NSImage(systemSymbolName: mode.icon, accessibilityDescription: mode.title)
            item.toolTip = binding.displayString
            modesMenu.addItem(item)
        }
        let modesItem = NSMenuItem(title: "Byt läge", action: nil, keyEquivalent: "")
        modesItem.submenu = modesMenu
        menu.addItem(modesItem)

        menu.addItem(.separator())

        menu.addItem(NSMenuItem(title: "Play/Pause", action: #selector(togglePlayPause), keyEquivalent: " "))
        menu.addItem(NSMenuItem(title: "Nästa låt", action: #selector(nextTrack), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Föregående låt", action: #selector(previousTrack), keyEquivalent: ""))

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Sök uppdatering…", action: #selector(checkForUpdates), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Tillåt Spotify-åtkomst…", action: #selector(openSpotifyAccess), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Inställningar…", action: #selector(openSettings), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Avsluta Notchy", action: #selector(quit), keyEquivalent: "q"))

        menu.items.forEach { if $0.action != nil { $0.target = self } }
        statusItem?.menu = menu
    }

    @objc private func selectNotch() {
        appState.selectPresentation(.notch)
    }

    @objc private func selectFloating() {
        appState.selectPresentation(.floating)
    }

    @objc private func selectMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = NotchMode(rawValue: raw) else { return }
        appState.selectMode(mode)
    }

    @objc private func togglePlayPause() {
        appState.mediaController.togglePlayPause()
    }

    @objc private func nextTrack() {
        appState.mediaController.nextTrack()
    }

    @objc private func previousTrack() {
        appState.mediaController.previousTrack()
    }

    @objc private func checkForUpdates() {
        Task { @MainActor in
            await appState.updateChecker.check()
            if appState.updateChecker.availableUpdate != nil {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }
        }
    }

    @objc private func openSpotifyAccess() {
        appState.mediaController.recheckAutomationAccess()
        SpotifyPermissionPrompter.showAlert(mediaController: appState.mediaController)
    }

    @objc private func openSettings() {
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
