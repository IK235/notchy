import Combine
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    @Published var isNotchExpanded = false
    @Published var activeMode: NotchMode = .music
    @Published var presentationMode: PresentationMode = .notch
    @Published var pinExpanded = false
    @Published var notchMetrics = NotchLayoutMetrics()

    let mediaController = MediaController()
    let notesStore = NotesStore()
    let speechDictationService = SpeechDictationService()
    let timerStore = TimerStore()
    let clipboardStore = ClipboardStore()
    let fileShelfStore = FileShelfStore()
    let calendarStore = CalendarStore()
    let systemInfoStore = SystemInfoStore()
    let weatherStore = WeatherStore()
    let notificationStore = NotificationStore()
    let footballStore = FootballStore()
    let hotkeyManager = HotkeyManager()
    let globalHotkeyManager = GlobalHotkeyManager()
    let volumeController = SystemVolumeController()
    let updateChecker = UpdateChecker()

    var preferences: UserPreferences { UserPreferences.shared }

    private lazy var modeCoordinator = ModeCoordinator(appState: self)

    private static let presentationKey = "notchy.presentation.mode"
    private var cancellables = Set<AnyCancellable>()

    init() {
        if let raw = UserDefaults.standard.string(forKey: Self.presentationKey),
           let mode = PresentationMode(rawValue: raw) {
            presentationMode = mode
        }

        mediaController.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        forwardChanges(from: notesStore)
        forwardChanges(from: speechDictationService)
        forwardChanges(from: timerStore)
        forwardChanges(from: clipboardStore)
        forwardChanges(from: fileShelfStore)
        forwardChanges(from: calendarStore)
        forwardChanges(from: systemInfoStore)
        forwardChanges(from: weatherStore)
        forwardChanges(from: notificationStore)
        forwardChanges(from: footballStore)
        forwardChanges(from: preferences)
        forwardChanges(from: volumeController)
        forwardChanges(from: updateChecker)

        modeCoordinator.start()

        if !preferences.isEnabled(activeMode) {
            activeMode = preferences.enabledModesOrdered.first ?? .music
        }

        preferences.$enabledModes
            .receive(on: DispatchQueue.main)
            .sink { [weak self] modes in
                guard let self, !modes.contains(self.activeMode) else { return }
                self.activeMode = self.preferences.enabledModesOrdered.first ?? .music
                self.modeCoordinator.syncMonitoring()
            }
            .store(in: &cancellables)
    }

    private func forwardChanges(from store: some ObservableObject) {
        store.objectWillChange
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    var nowPlaying: NowPlayingInfo {
        mediaController.nowPlaying
    }

    var expandedSize: CGSize {
        if activeMode == .football {
            if footballStore.isShowingDetail {
                let base = activeMode.expandedSize(for: presentationMode)
                let extra = NotchMode.footballDetailHeight - 168
                return CGSize(width: base.width, height: base.height + extra)
            }
            if footballStore.contentTab == .standings, footballStore.hasGroupedStandings {
                let base = activeMode.expandedSize(for: presentationMode)
                let extra = NotchMode.footballGroupedStandingsHeight - 168
                return CGSize(width: base.width, height: base.height + extra)
            }
        }
        return activeMode.expandedSize(for: presentationMode)
    }

    var collapsedNotchStyle: CollapsedNotchStyle {
        notchMetrics.hasNotch ? .liveIsland : .compact
    }

    func selectMode(_ mode: NotchMode) {
        guard preferences.isEnabled(mode) else { return }
        activeMode = mode
        modeCoordinator.syncMonitoring()
    }

    func stopAllServices() {
        speechDictationService.stop()
        mediaController.stopMonitoring()
        clipboardStore.stopMonitoring()
        calendarStore.stopMonitoring()
        systemInfoStore.stopMonitoring()
        weatherStore.stopMonitoring()
        notificationStore.stopMonitoring()
        footballStore.stopMonitoring()
        hotkeyManager.stop()
        globalHotkeyManager.stop()
    }

    func selectPresentation(_ mode: PresentationMode) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            presentationMode = mode
            if mode == .floating {
                isNotchExpanded = false
            }
        }
        UserDefaults.standard.set(mode.rawValue, forKey: Self.presentationKey)
    }
}
