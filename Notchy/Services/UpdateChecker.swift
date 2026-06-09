import Foundation

struct ReleaseManifest: Decodable, Equatable {
    let version: String
    let downloadURL: String
    let releaseNotes: [String]

    enum CodingKeys: String, CodingKey {
        case version
        case downloadURL = "download_url"
        case releaseNotes = "release_notes"
    }
}

struct UpdateInfo: Equatable {
    let manifest: ReleaseManifest
    let currentVersion: String
}

@MainActor
final class UpdateChecker: ObservableObject {
    @Published private(set) var availableUpdate: UpdateInfo?
    @Published private(set) var lastCheckMessage = ""

    static let defaultManifestURL = URL(
        string: "https://raw.githubusercontent.com/IK235/notchy/main/releases/latest.json"
    )!

    func checkIfNeeded(preferences: UserPreferences) async {
        guard preferences.checkUpdatesOnLaunch else { return }
        await check()
    }

    func check(manifestURL: URL = UpdateChecker.defaultManifestURL) async {
        lastCheckMessage = "Söker uppdatering…"
        do {
            var request = URLRequest(url: manifestURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                lastCheckMessage = "Kunde inte nå uppdateringsservern"
                return
            }
            let manifest = try JSONDecoder().decode(ReleaseManifest.self, from: data)
            let current = AppSettings.appVersion
            if isNewer(manifest.version, than: current) {
                availableUpdate = UpdateInfo(manifest: manifest, currentVersion: current)
                lastCheckMessage = "Version \(manifest.version) finns"
            } else {
                availableUpdate = nil
                lastCheckMessage = "Du har senaste versionen"
            }
        } catch {
            lastCheckMessage = "Kunde inte kontrollera uppdateringar"
        }
    }

    func isNewer(_ remote: String, than local: String) -> Bool {
        compareVersions(remote, local) == .orderedDescending
    }

    private func compareVersions(_ lhs: String, _ rhs: String) -> ComparisonResult {
        let left = lhs.split(separator: ".").compactMap { Int($0) }
        let right = rhs.split(separator: ".").compactMap { Int($0) }
        let count = max(left.count, right.count)
        for index in 0..<count {
            let l = index < left.count ? left[index] : 0
            let r = index < right.count ? right[index] : 0
            if l < r { return .orderedAscending }
            if l > r { return .orderedDescending }
        }
        return .orderedSame
    }
}
