import Combine
import Foundation

@MainActor
final class SystemVolumeController: ObservableObject {
    @Published private(set) var volume: Int = 50

    func refresh() {
        if case .success(let value) = AppleScriptRunner.run("output volume of (get volume settings)"),
           let level = Int(value) {
            volume = min(max(level, 0), 100)
        }
    }

    func setVolume(_ level: Int) {
        let clamped = min(max(level, 0), 100)
        volume = clamped
        _ = AppleScriptRunner.run("set volume output volume \(clamped)")
    }
}
