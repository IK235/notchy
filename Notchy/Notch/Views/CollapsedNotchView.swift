import SwiftUI

struct CollapsedNotchView: View {
    @EnvironmentObject private var appState: AppState
    @ObservedObject var mediaController: MediaController
    var style: CollapsedNotchStyle = .compact

    init(mediaController: MediaController, style: CollapsedNotchStyle = .compact) {
        _mediaController = ObservedObject(wrappedValue: mediaController)
        self.style = style
    }

    private var metrics: NotchLayoutMetrics { appState.notchMetrics }
    private var textSlotWidth: CGFloat {
        max(metrics.liveIslandWingSlot - 10 - 22 - 6, 20)
    }

    var body: some View {
        Group {
            if style == .liveIsland {
                liveIslandContent
            } else {
                compactContent
            }
        }
        .padding(.horizontal, style == .liveIsland ? 0 : (metrics.hasNotch ? 4 : 16))
        .frame(height: barHeight)
    }

    private var barHeight: CGFloat? {
        guard metrics.hasNotch else { return style == .liveIsland ? 36 : nil }
        return style == .liveIsland ? max(metrics.notchHeight + 2, 36) : metrics.notchHeight
    }

    // MARK: - Live island (alla lägen)

    @ViewBuilder
    private var liveIslandContent: some View {
        switch appState.activeMode {
        case .music:
            musicLiveIsland
        case .weather:
            weatherLiveIsland
        case .timer:
            timerLiveIsland
        case .notes:
            notesLiveIsland
        case .clipboard:
            clipboardLiveIsland
        case .calendar:
            calendarLiveIsland
        case .system:
            systemLiveIsland
        case .notifications:
            notificationsLiveIsland
        case .football:
            footballLiveIsland
        }
    }

    private var musicLiveIsland: some View {
        let np = mediaController.nowPlaying

        return CollapsedLiveIslandLayout(metrics: metrics) {
            HStack(spacing: 6) {
                ArtworkThumbnail(
                    artwork: np.artwork,
                    placeholderIcon: "music.note",
                    cornerRadius: 5,
                    size: 22
                )
                MarqueeText(text: np.collapsedTrackLine(style: appState.preferences.collapsedMusicStyle))
                    .frame(width: textSlotWidth, alignment: .leading)
                    .clipped()
            }
        } right: {
            collapsedMusicPlayControl(for: np)
        }
    }

    @ViewBuilder
    private func collapsedMusicPlayControl(for np: NowPlayingInfo) -> some View {
        let hasSource = mediaController.activeSource != nil
        Button {
            mediaController.togglePlayPause()
        } label: {
            Group {
                if np.isPlaying {
                    AudioVisualizerView(isAnimating: true, barCount: 3, color: NotchyTheme.accent)
                        .frame(width: 18, height: 14)
                } else if hasSource || np.source != .none {
                    Image(systemName: "play.fill")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(NotchyTheme.secondary)
                } else {
                    modeDot(.music)
                }
            }
            .frame(width: 22, height: 22)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!hasSource)
        .help(hasSource ? "Play/Pause" : "Starta Apple Music eller Spotify")
    }

    private var weatherLiveIsland: some View {
        let store = appState.weatherStore
        let w = store.weather

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: w.symbol, color: .blue),
                text: store.statusMessage.isEmpty
                    ? "\(w.temperatureFormatted) \(w.condition)"
                    : store.statusMessage,
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            Text(w.locationName)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(NotchyTheme.secondary)
                .lineLimit(1)
        }
    }

    private var timerLiveIsland: some View {
        let timer = appState.timerStore

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: "timer", color: .cyan),
                text: timer.isActive ? "Timer" : "Ingen timer",
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            if timer.isActive {
                Text(timer.displayTime)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(NotchyTheme.primary)
            } else {
                modeDot(.timer)
            }
        }
    }

    private var notesLiveIsland: some View {
        let dictation = appState.speechDictationService

        return CollapsedLiveIslandLayout(metrics: metrics) {
            if dictation.isListening {
                DictationIndicator()
            } else {
                CollapsedIslandTextSlot(
                    icon: CollapsedModeIcon(systemName: "note.text", color: .yellow),
                    text: appState.notesStore.preview,
                    slotWidth: metrics.liveIslandWingSlot - 10
                )
            }
        } right: {
            if dictation.isListening {
                Image(systemName: "mic.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.red.opacity(0.9))
            } else {
                let count = appState.notesStore.wordCount
                if count > 0 {
                    Text("\(count) ord")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(NotchyTheme.secondary)
                } else {
                    modeDot(.notes)
                }
            }
        }
    }

    private var clipboardLiveIsland: some View {
        let clips = appState.clipboardStore.items
        let files = appState.fileShelfStore.items
        let summary: String = {
            if let file = files.first?.displayName { return file }
            if let clip = clips.first?.preview { return clip }
            return "Tomt"
        }()

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: "doc.on.clipboard", color: .purple),
                text: summary,
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            if !files.isEmpty || !clips.isEmpty {
                HStack(spacing: 4) {
                    if !files.isEmpty {
                        Text("\(files.count) fil")
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundStyle(.purple.opacity(0.95))
                    }
                    if !clips.isEmpty {
                        Text("\(clips.count)")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(NotchyTheme.primary)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.12)))
            } else {
                modeDot(.clipboard)
            }
        }
    }

    private var calendarLiveIsland: some View {
        let event = appState.calendarStore.nextEvent

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: "calendar", color: .pink),
                text: event?.title ?? appState.calendarStore.statusMessage,
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            if let event {
                Text(event.relativeLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(NotchyTheme.secondary)
                    .lineLimit(1)
            } else {
                modeDot(.calendar)
            }
        }
    }

    private var systemLiveIsland: some View {
        let sys = appState.systemInfoStore

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: sys.batteryIcon, color: .green),
                text: "Batteri \(sys.batteryLevel)%",
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            Text(String(format: "RAM %.0f%%", sys.memoryProgress * 100))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(NotchyTheme.secondary)
        }
    }

    private var notificationsLiveIsland: some View {
        let notes = appState.notificationStore.notifications

        return CollapsedLiveIslandLayout(metrics: metrics) {
            CollapsedIslandTextSlot(
                icon: CollapsedModeIcon(systemName: "bell.fill", color: .indigo),
                text: notes.first?.preview ?? appState.notificationStore.statusMessage,
                slotWidth: metrics.liveIslandWingSlot - 10
            )
        } right: {
            if !notes.isEmpty {
                Text("\(notes.count)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(NotchyTheme.primary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.white.opacity(0.12)))
            } else {
                modeDot(.notifications)
            }
        }
    }

    private var footballLiveIsland: some View {
        let store = appState.footballStore
        let match = store.headlineMatch(for: store.focusedCompetitionCode)

        return CollapsedLiveIslandLayout(metrics: metrics) {
            if let match {
                HStack(spacing: 5) {
                    TeamCrestView(url: match.homeCrestURL, size: 16)
                    Text(match.scoreLine)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundStyle(match.isLive ? .green : NotchyTheme.primary)
                        .lineLimit(1)
                    TeamCrestView(url: match.awayCrestURL, size: 16)
                }
            } else {
                CollapsedIslandTextSlot(
                    icon: CollapsedModeIcon(systemName: "soccerball", color: .mint),
                    text: store.statusMessage,
                    slotWidth: metrics.liveIslandWingSlot - 10
                )
            }
        } right: {
            if let match {
                Text(match.statusLabel)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(match.isLive ? .green : NotchyTheme.secondary)
            } else {
                modeDot(.football)
            }
        }
    }

    private func modeDot(_ mode: NotchMode) -> some View {
        Circle()
            .fill(mode.accentColor.opacity(0.75))
            .frame(width: 5, height: 5)
    }

    // MARK: - Kompakt (Mac utan notch)

    @ViewBuilder
    private var compactContent: some View {
        switch appState.activeMode {
        case .music:
            compactMusic
        default:
            HStack(spacing: 0) {
                Image(systemName: appState.activeMode.icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(appState.activeMode.accentColor)
                Spacer(minLength: 6)
                compactTrailing
            }
        }
    }

    private var compactMusic: some View {
        let np = mediaController.nowPlaying

        return HStack(spacing: 0) {
            ArtworkThumbnail(
                artwork: np.artwork,
                placeholderIcon: "music.note",
                cornerRadius: 5,
                size: 20
            )
            Spacer(minLength: 6)
            collapsedCompactMusicPlayControl(for: np)
        }
    }

    private func collapsedCompactMusicPlayControl(for np: NowPlayingInfo) -> some View {
        let hasSource = mediaController.activeSource != nil
        return Button {
            mediaController.togglePlayPause()
        } label: {
            Group {
                if np.isPlaying {
                    AudioVisualizerView(isAnimating: true, barCount: 3, color: NotchyTheme.accent)
                        .frame(width: 16, height: 13)
                } else if hasSource || np.source != .none {
                    Image(systemName: "play.fill")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(NotchyTheme.secondary)
                } else {
                    modeDot(.music)
                }
            }
            .frame(width: 20, height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!hasSource)
    }

    @ViewBuilder
    private var compactTrailing: some View {
        switch appState.activeMode {
        case .timer where appState.timerStore.isActive:
            Text(appState.timerStore.displayTime)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(NotchyTheme.secondary)
        default:
            modeDot(appState.activeMode)
        }
    }
}
