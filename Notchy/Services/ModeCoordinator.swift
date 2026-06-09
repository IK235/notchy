import Combine
import Foundation

/// Startar/stoppar bakgrundstjänster per aktivt läge (lazy loading).
@MainActor
final class ModeCoordinator {
    private let appState: AppState
    private var cancellables = Set<AnyCancellable>()

    init(appState: AppState) {
        self.appState = appState
    }

    func start() {
        syncMonitoring()

        appState.$activeMode
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.syncMonitoring() }
            .store(in: &cancellables)

        appState.preferences.$enabledModes
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.syncMonitoring() }
            .store(in: &cancellables)
    }

    func syncMonitoring() {
        let prefs = appState.preferences
        let mode = appState.activeMode

        setMonitoring(appState.mediaController, active: prefs.isEnabled(.music))
        setMonitoring(appState.clipboardStore, active: prefs.isEnabled(.clipboard) && mode == .clipboard)
        setMonitoring(appState.calendarStore, active: prefs.isEnabled(.calendar) && mode == .calendar)
        setMonitoring(appState.systemInfoStore, active: prefs.isEnabled(.system) && mode == .system)
        setMonitoring(appState.weatherStore, active: prefs.isEnabled(.weather) && mode == .weather)
        setMonitoring(appState.notificationStore, active: prefs.isEnabled(.notifications) && mode == .notifications)
        setMonitoring(appState.footballStore, active: prefs.isEnabled(.football) && mode == .football)
    }

    private func setMonitoring(_ store: AnyObject, active: Bool) {
        switch store {
        case let media as MediaController:
            active ? media.startMonitoring() : media.stopMonitoring()
        case let clipboard as ClipboardStore:
            active ? clipboard.startMonitoring() : clipboard.stopMonitoring()
        case let calendar as CalendarStore:
            active ? calendar.startMonitoring() : calendar.stopMonitoring()
        case let system as SystemInfoStore:
            active ? system.startMonitoring() : system.stopMonitoring()
        case let weather as WeatherStore:
            active ? weather.startMonitoring() : weather.stopMonitoring()
        case let notifications as NotificationStore:
            active ? notifications.startMonitoring() : notifications.stopMonitoring()
        case let football as FootballStore:
            active ? football.startMonitoring() : football.stopMonitoring()
        default:
            break
        }
    }
}
