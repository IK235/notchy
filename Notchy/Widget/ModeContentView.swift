import AppKit
import SwiftUI

struct ModeContentView: View {
    @EnvironmentObject private var appState: AppState
    var compact: Bool = false

    var body: some View {
        Group {
            switch appState.activeMode {
            case .music:
                MusicModeView(
                    mediaController: appState.mediaController,
                    volumeController: appState.volumeController,
                    style: compact ? .notch : .standard
                )
            case .notes:
                NotesModeView()
            case .timer:
                TimerModeView(compact: compact)
            case .clipboard:
                ClipboardModeView()
            case .calendar:
                CalendarModeView()
            case .system:
                SystemModeView()
            case .weather:
                WeatherModeView()
            case .notifications:
                NotificationsModeView()
            case .football:
                FootballModeView()
            }
        }
    }
}
