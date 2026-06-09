import SwiftUI

struct TimerModeView: View {
    @EnvironmentObject private var appState: AppState
    var compact: Bool = false

    private let presets = [5, 10, 15, 25, 30]

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            if appState.timerStore.isActive {
                activeTimer
            } else {
                presetPicker
            }
        }
    }

    private var activeTimer: some View {
        VStack(spacing: compact ? 8 : 10) {
            Text(appState.timerStore.displayTime)
                .font(.system(size: compact ? 28 : 36, weight: .light, design: .monospaced))
                .foregroundStyle(.white)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.12)).frame(height: 4)
                    Capsule()
                        .fill(Color.cyan)
                        .frame(width: geo.size.width * appState.timerStore.progress, height: 4)
                }
            }
            .frame(height: 4)

            HStack(spacing: 16) {
                Button {
                    appState.timerStore.togglePause()
                } label: {
                    Image(systemName: appState.timerStore.isRunning ? "pause.fill" : "play.fill")
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button {
                    appState.timerStore.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .foregroundStyle(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var presetPicker: some View {
        VStack(spacing: compact ? 6 : 10) {
            Text("Välj tid")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.6))

            HStack(spacing: compact ? 6 : 8) {
                ForEach(presets, id: \.self) { minutes in
                    Button {
                        appState.timerStore.start(minutes: minutes)
                    } label: {
                        Text("\(minutes)m")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: compact ? 40 : 44, height: compact ? 28 : 32)
                            .background(Color.cyan.opacity(0.25))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
