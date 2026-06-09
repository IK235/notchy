import Foundation

/// Håller football-data.org under gratisgränsen (10 anrop/min).
actor FootballDataRateLimiter {
    static let shared = FootballDataRateLimiter()

    private var requestTimes: [Date] = []
    private let maxPerMinute = 8

    func acquire() async {
        let now = Date()
        requestTimes.removeAll { now.timeIntervalSince($0) > 60 }
        if requestTimes.count >= maxPerMinute, let oldest = requestTimes.first {
            let wait = 60 - now.timeIntervalSince(oldest) + 0.3
            if wait > 0 {
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
            }
        }
        requestTimes.append(Date())
    }
}
