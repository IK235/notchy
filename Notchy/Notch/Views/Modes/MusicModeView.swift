import SwiftUI

enum MusicViewStyle {
    case notch
    case standard
}

struct MusicModeView: View {
    @ObservedObject var mediaController: MediaController
    @ObservedObject var volumeController: SystemVolumeController
    var style: MusicViewStyle = .standard

    private var nowPlaying: NowPlayingInfo { mediaController.nowPlaying }

    var body: some View {
        VStack(spacing: style == .notch ? 10 : 12) {
            trackRow
            progressSection
            volumeSection
            controlsRow

            if nowPlaying.source != .none {
                Text(nowPlaying.source.displayName)
                    .font(.system(size: 9))
                    .foregroundStyle(NotchyTheme.tertiary)
            }
        }
        .onAppear { volumeController.refresh() }
    }

    private var trackRow: some View {
        HStack(spacing: 11) {
            albumArt

            VStack(alignment: .leading, spacing: 2) {
                Text(nowPlaying.title)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(NotchyTheme.primary)
                    .lineLimit(1)

                Text(nowPlaying.artist)
                    .font(.system(size: 11.5))
                    .foregroundStyle(NotchyTheme.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if nowPlaying.isPlaying {
                AudioVisualizerView(isAnimating: true, barCount: 3, color: NotchyTheme.accent)
                    .frame(width: 20, height: 16)
            }
        }
    }

    @ViewBuilder
    private var albumArt: some View {
        ArtworkThumbnail(
            artwork: nowPlaying.artwork,
            placeholderIcon: nowPlaying.source == .spotify ? "music.note.list" : "music.note",
            cornerRadius: 7,
            size: 42
        )
    }

    private var progressSection: some View {
        HStack(spacing: 7) {
            Text(nowPlaying.elapsedFormatted)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(NotchyTheme.tertiary)
                .frame(width: 32, alignment: .leading)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.14))
                        .frame(height: 2.5)
                    Capsule()
                        .fill(NotchyTheme.primary)
                        .frame(
                            width: max(geo.size.width * nowPlaying.progress, nowPlaying.progress > 0 ? 2 : 0),
                            height: 2.5
                        )
                }
            }
            .frame(height: 2.5)

            Text(nowPlaying.durationFormatted)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(NotchyTheme.tertiary)
                .frame(width: 32, alignment: .trailing)
        }
    }

    private var volumeSection: some View {
        HStack(spacing: 8) {
            Image(systemName: "speaker.fill")
                .font(.system(size: 9))
                .foregroundStyle(NotchyTheme.tertiary)
            Slider(
                value: Binding(
                    get: { Double(volumeController.volume) },
                    set: { volumeController.setVolume(Int($0)) }
                ),
                in: 0...100
            )
            .controlSize(.mini)
            Image(systemName: "speaker.wave.3.fill")
                .font(.system(size: 9))
                .foregroundStyle(NotchyTheme.tertiary)
        }
    }

    private var controlsRow: some View {
        let hasSource = mediaController.activeSource?.canControlPlayback == true
        return HStack(spacing: 0) {
            controlButton(
                mediaController.isTrackSaved ? "heart.fill" : "heart",
                size: 12.5,
                enabled: hasSource,
                active: mediaController.isTrackSaved
            ) {
                mediaController.saveCurrentTrack()
            }
            Spacer(minLength: 0)
            controlButton("backward.fill", size: 13.5, enabled: hasSource) { mediaController.previousTrack() }
            Spacer(minLength: 0)
            controlButton(nowPlaying.isPlaying ? "pause.fill" : "play.fill", size: 15, enabled: hasSource) {
                mediaController.togglePlayPause()
            }
            Spacer(minLength: 0)
            controlButton("forward.fill", size: 13.5, enabled: hasSource) { mediaController.nextTrack() }
            Spacer(minLength: 0)
            controlButton(
                "shuffle",
                size: 12.5,
                enabled: hasSource,
                active: mediaController.isShuffling
            ) {
                mediaController.toggleShuffle()
            }
            Spacer(minLength: 0)
            controlButton(
                mediaController.repeatMode.iconName,
                size: 12.5,
                enabled: hasSource,
                active: mediaController.repeatMode.isActive
            ) {
                mediaController.toggleRepeat()
            }
        }
        .padding(.horizontal, 2)
    }

    private func controlButton(
        _ systemName: String,
        size: CGFloat,
        enabled: Bool,
        active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .medium))
                .foregroundStyle(
                    active
                        ? NotchyTheme.accent
                        : NotchyTheme.primary.opacity(enabled ? 0.92 : 0.28)
                )
                .frame(width: 26, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .help(enabled ? "" : "Starta Apple Music eller Spotify")
    }
}
