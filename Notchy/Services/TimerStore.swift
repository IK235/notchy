import AppKit
import Combine
import Foundation

@MainActor
final class TimerStore: ObservableObject {
    @Published private(set) var remainingSeconds: Int = 0
    @Published private(set) var isRunning = false
    @Published private(set) var totalSeconds: Int = 0

    private var tickTimer: Timer?

    var isActive: Bool { remainingSeconds > 0 || isRunning }

    var displayTime: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return 1 - Double(remainingSeconds) / Double(totalSeconds)
    }

    func start(minutes: Int) {
        stop()
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
        isRunning = true
        startTicking()
    }

    func start(seconds: Int) {
        stop()
        totalSeconds = seconds
        remainingSeconds = seconds
        isRunning = true
        startTicking()
    }

    func togglePause() {
        guard remainingSeconds > 0 else { return }
        isRunning.toggle()
        if isRunning {
            startTicking()
        } else {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        isRunning = false
        remainingSeconds = 0
        totalSeconds = 0
    }

    private func startTicking() {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    private func tick() {
        guard isRunning, remainingSeconds > 0 else { return }
        remainingSeconds -= 1
        if remainingSeconds == 0 {
            isRunning = false
            tickTimer?.invalidate()
            tickTimer = nil
            NSSound.beep()
        }
    }
}
