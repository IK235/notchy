import AppKit
import Combine
import Foundation

@MainActor
final class MediaController: ObservableObject {
    @Published private(set) var nowPlaying = NowPlayingInfo()
    @Published private(set) var lastError: String?
    @Published private(set) var isAutomationDenied = false
    @Published private(set) var isShuffling = false
    @Published private(set) var repeatMode: RepeatMode = .off
    @Published private(set) var isTrackSaved = false

    private var pollTimer: Timer?
    private let pollInterval: TimeInterval = 0.6
    private var cachedArtworkURL: String?
    private var cachedArtwork: NSImage?
    private var cachedArtworkKey: String?
    private var lastGoodNowPlaying: NowPlayingInfo?
    private var lastGoodFetch = Date.distantPast
    private var consecutiveFailures = 0
    private var artworkLoadTask: Task<Void, Never>?
    private var lastActiveSource: MediaSource = .none
    private var ignorePlaybackPollUntil: Date?
    private var lastAutomationCheck = Date.distantPast
    private static let staleGrace: TimeInterval = 45
    private static let automationRecheckInterval: TimeInterval = 45
    private static let playbackCommandGrace: TimeInterval = 0.9
    private static let fieldDelimiter = "<<N>>"

    func startMonitoring() {
        recheckAutomationAccess()
        refresh()
        pollTimer?.invalidate()
        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    func stopMonitoring() {
        pollTimer?.invalidate()
        pollTimer = nil
        artworkLoadTask?.cancel()
        artworkLoadTask = nil
    }

    func refresh() {
        let spotify = fetchFromSpotify()
        let appleMusic = fetchFromAppleMusic()

        if let info = selectPreferredInfo(spotify: spotify, appleMusic: appleMusic) {
            noteSuccess(info)
            return
        }

        consecutiveFailures += 1

        if let cached = lastGoodNowPlaying,
           Date().timeIntervalSince(lastGoodFetch) < Self.staleGrace {
            if nowPlaying.source == .none {
                apply(cached)
            }
            return
        }

        if UserPreferences.shared.useMediaRemoteFallback,
           let snapshot = MediaRemoteClient.fetchSnapshot() {
            noteSuccess(MediaRemoteClient.toNowPlayingInfo(snapshot))
            return
        }

        if availableSource() != nil,
           Date().timeIntervalSince(lastAutomationCheck) > Self.automationRecheckInterval {
            recheckAutomationAccess()
        }

        if nowPlaying.source != .none, availableSource() == nil {
            nowPlaying = NowPlayingInfo()
            cachedArtworkURL = nil
            cachedArtwork = nil
            cachedArtworkKey = nil
            lastGoodNowPlaying = nil
        }
    }

    private func noteSuccess(_ info: NowPlayingInfo) {
        consecutiveFailures = 0
        isAutomationDenied = false
        lastGoodNowPlaying = info
        lastGoodFetch = Date()
        apply(info)
        refreshPlaybackOptions(for: info.source)
    }

    private func apply(_ info: NowPlayingInfo) {
        lastError = nil
        var info = info
        if let until = ignorePlaybackPollUntil, Date() < until {
            info.isPlaying = nowPlaying.isPlaying
            info.isPaused = nowPlaying.isPaused
        }
        let key = info.trackKey
        let trackChanged = key != nowPlaying.trackKey
        var merged = info

        if trackChanged {
            artworkLoadTask?.cancel()
        }

        if key == cachedArtworkKey, let cachedArtwork {
            merged.artwork = cachedArtwork
        } else if !trackChanged, merged.artwork == nil, let existingArtwork = nowPlaying.artwork {
            merged.artwork = existingArtwork
        }

        if !trackChanged, merged.artworkURL == nil {
            merged.artworkURL = nowPlaying.artworkURL
        }

        nowPlaying = merged

        guard merged.artwork == nil, merged.source != .none else { return }
        scheduleArtworkLoad(for: merged, key: key)
    }

    /// Välj rätt källa när både Spotify och Apple Music är öppna.
    private func selectPreferredInfo(spotify: NowPlayingInfo?, appleMusic: NowPlayingInfo?) -> NowPlayingInfo? {
        let candidates = [spotify, appleMusic].compactMap { $0 }
        guard !candidates.isEmpty else { return nil }

        if let playing = candidates.first(where: \.isPlaying) {
            lastActiveSource = playing.source
            return playing
        }

        if let paused = candidates.first(where: \.isPaused) {
            lastActiveSource = paused.source
            return paused
        }

        if candidates.count == 1 {
            lastActiveSource = candidates[0].source
            return candidates[0]
        }

        let frontBundle = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        if frontBundle == "com.spotify.client", let spotify { return spotify }
        if frontBundle == "com.apple.Music", let appleMusic { return appleMusic }

        if lastActiveSource != .none,
           let preferred = candidates.first(where: { $0.source == lastActiveSource }) {
            return preferred
        }

        return spotify ?? appleMusic
    }

    private func parseMediaFields(_ result: String, minimumCount: Int) -> [String]? {
        let parts = result.components(separatedBy: Self.fieldDelimiter)
        guard parts.count >= minimumCount else { return nil }
        return parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private func scheduleArtworkLoad(for info: NowPlayingInfo, key: String) {
        artworkLoadTask?.cancel()
        artworkLoadTask = Task { @MainActor in
            let image = await loadArtwork(for: info)
            guard !Task.isCancelled else { return }
            guard nowPlaying.trackKey == key else { return }
            guard let image else { return }

            cachedArtwork = image
            cachedArtworkKey = key
            if let url = info.artworkURL {
                cachedArtworkURL = url
            }

            var updated = nowPlaying
            updated.artwork = image
            nowPlaying = updated
        }
    }

    private func loadArtwork(for info: NowPlayingInfo) async -> NSImage? {
        switch info.source {
        case .spotify:
            return await fetchSpotifyArtwork(urlString: info.artworkURL)
        case .appleMusic:
            return await fetchAppleMusicArtwork()
        case .none:
            return nil
        case .other:
            return info.artwork
        }
    }

    func requestAutomationAccess() {
        recheckAutomationAccess()
    }

    /// Verifierar Automation med ett enkelt kommando (kräver inte att en låt spelas).
    func recheckAutomationAccess() {
        lastAutomationCheck = Date()
        guard let source = availableSource() else {
            isAutomationDenied = false
            return
        }

        let script: String
        switch source {
        case .spotify:
            script = "tell application id \"com.spotify.client\" to get version"
        case .appleMusic:
            script = "tell application id \"com.apple.Music\" to get version"
        case .none, .other:
            isAutomationDenied = false
            return
        }

        switch AppleScriptRunner.run(script) {
        case .success:
            isAutomationDenied = false
            if lastError?.contains("Automation") == true {
                lastError = nil
            }
        case .failure(let error) where error.code == -1743 || error.code == -1744:
            isAutomationDenied = true
            lastError = "Tillåt Notchy under Systeminställningar → Integritet → Automation"
        default:
            break
        }
    }

    func togglePlayPause() {
        guard let source = activeSource else {
            openPreferredPlayer()
            return
        }
        ignorePlaybackPollUntil = Date().addingTimeInterval(Self.playbackCommandGrace)
        applyOptimisticPlayPause(for: source)
        switch source {
        case .spotify:
            runControlScript(
                "tell application id \"com.spotify.client\" to playpause",
                app: "Spotify"
            )
        case .appleMusic:
            runControlScript("tell application id \"com.apple.Music\" to playpause", app: "Music")
        case .none, .other:
            break
        }
        Task { await burstRefresh() }
    }

    private func applyOptimisticPlayPause(for source: MediaSource) {
        guard nowPlaying.source == source || nowPlaying.source == .none else { return }
        var updated = nowPlaying
        if updated.source == .none {
            updated.source = source
            updated.title = updated.title == "Ingen musik spelas" ? "Spelar…" : updated.title
        }
        let playing = updated.isPlaying
        updated.isPlaying = !playing
        updated.isPaused = playing
        nowPlaying = updated
        lastError = nil
    }

    func nextTrack() {
        guard let source = activeSource else { return }
        switch source {
        case .spotify:
            runControlScript("tell application id \"com.spotify.client\" to next track", app: "Spotify")
        case .appleMusic:
            runControlScript("tell application id \"com.apple.Music\" to next track", app: "Music")
        case .none, .other:
            break
        }
        Task { await burstRefresh() }
    }

    func previousTrack() {
        guard let source = activeSource else { return }
        switch source {
        case .spotify:
            runControlScript("tell application id \"com.spotify.client\" to previous track", app: "Spotify")
        case .appleMusic:
            runControlScript("tell application id \"com.apple.Music\" to previous track", app: "Music")
        case .none, .other:
            break
        }
        Task { await burstRefresh() }
    }

    private func burstRefresh() async {
        for _ in 0..<5 {
            try? await Task.sleep(for: .milliseconds(280))
            refresh()
        }
    }

    func toggleShuffle() {
        guard let source = activeSource else { return }
        isShuffling.toggle()
        lastError = nil
        switch source {
        case .spotify:
            runControlScript(
                "tell application id \"com.spotify.client\" to set shuffling to not shuffling",
                app: "Spotify"
            )
        case .appleMusic:
            runControlScript(
                """
                tell application id "com.apple.Music"
                    set shuffle enabled to not shuffle enabled
                end tell
                """,
                app: "Music"
            )
        case .none, .other:
            break
        }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            refresh()
        }
    }

    func toggleRepeat() {
        guard let source = activeSource else { return }
        repeatMode = repeatMode.next(for: source)
        lastError = nil
        switch source {
        case .spotify:
            runControlScript(
                "tell application id \"com.spotify.client\" to set repeating to not repeating",
                app: "Spotify"
            )
        case .appleMusic:
            runControlScript(
                """
                tell application id "com.apple.Music"
                    set r to song repeat
                    if r is off then
                        set song repeat to one
                    else if r is one then
                        set song repeat to all
                    else
                        set song repeat to off
                    end if
                end tell
                """,
                app: "Music"
            )
        case .none, .other:
            break
        }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            refresh()
        }
    }

    func saveCurrentTrack() {
        guard let source = activeSource else { return }
        isTrackSaved = true
        lastError = nil
        switch source {
        case .spotify:
            runControlScript(
                """
                tell application id "com.spotify.client"
                    try
                        save current track
                    end try
                end tell
                """,
                app: "Spotify"
            )
        case .appleMusic:
            runControlScript(
                """
                tell application id "com.apple.Music"
                    set loved of current track to true
                end tell
                """,
                app: "Music"
            )
        case .none, .other:
            break
        }
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            refresh()
        }
    }

    private func refreshPlaybackOptions(for source: MediaSource) {
        guard source.canControlPlayback else {
            isShuffling = false
            repeatMode = .off
            isTrackSaved = false
            return
        }

        switch source {
        case .spotify:
            guard let result = runQueryScript(
                """
                tell application id "com.spotify.client"
                    set savedTrack to false
                    try
                        set savedTrack to saved of current track
                    end try
                    return (shuffling as string) & "|||" & (repeating as string) & "|||" & (savedTrack as string)
                end tell
                """
            ) else { return }
            let parts = result.components(separatedBy: "|||")
            guard parts.count >= 3 else { return }
            isShuffling = parts[0].lowercased() == "true"
            repeatMode = parts[1].lowercased() == "true" ? .all : .off
            isTrackSaved = parts[2].lowercased() == "true"
        case .appleMusic:
            guard let result = runQueryScript(
                """
                tell application id "com.apple.Music"
                    set lovedTrack to false
                    try
                        set lovedTrack to loved of current track
                    end try
                    return (shuffle enabled as string) & "|||" & (song repeat as string) & "|||" & (lovedTrack as string)
                end tell
                """
            ) else { return }
            let parts = result.components(separatedBy: "|||")
            guard parts.count >= 3 else { return }
            isShuffling = parts[0].lowercased() == "true"
            repeatMode = RepeatMode(rawValue: parts[1].lowercased()) ?? .off
            isTrackSaved = parts[2].lowercased() == "true"
        case .none, .other:
            break
        }
    }

    /// Spotify/Music som körs just nu — även när uppspelning är stoppad.
    var activeSource: MediaSource? {
        if nowPlaying.source != .none { return nowPlaying.source }
        if let running = availableSource() { return running }
        if lastActiveSource != .none { return lastActiveSource }
        return nil
    }

    func availableSource() -> MediaSource? {
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == "com.spotify.client" }) {
            return .spotify
        }
        if NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == "com.apple.Music" }) {
            return .appleMusic
        }
        return nil
    }

    func openPreferredPlayer() {
        let workspace = NSWorkspace.shared
        if let url = workspace.urlForApplication(withBundleIdentifier: "com.spotify.client") {
            workspace.openApplication(at: url, configuration: .init())
        } else if let url = workspace.urlForApplication(withBundleIdentifier: "com.apple.Music") {
            workspace.openApplication(at: url, configuration: .init())
        }
    }

    // MARK: - Spotify

    private func fetchFromSpotify() -> NowPlayingInfo? {
        guard NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == "com.spotify.client" }) else {
            return nil
        }

        let delim = Self.fieldDelimiter
        let script = """
        tell application id "com.spotify.client"
            set ps to player state
            set trackName to name of current track
            set artistName to artist of current track
            set albumName to album of current track
            set trackId to id of current track
            set trackDuration to (duration of current track) / 1000
            set trackPosition to player position
            set isPlaying to (ps is playing)
            set isPaused to (ps is paused or ps is stopped)
            set artURL to ""
            try
                set artURL to artwork url of current track
            end try
            return trackName & "\(delim)" & artistName & "\(delim)" & albumName & "\(delim)" & (trackDuration as string) & "\(delim)" & (trackPosition as string) & "\(delim)" & (isPlaying as string) & "\(delim)" & artURL & "\(delim)" & (isPaused as string) & "\(delim)" & trackId
        end tell
        """

        guard let result = runQueryScript(script),
              let parts = parseMediaFields(result, minimumCount: 9) else { return nil }

        let artworkURL = parts[6].isEmpty ? nil : parts[6]

        return NowPlayingInfo(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            trackId: parts[8],
            artwork: nil,
            artworkURL: artworkURL,
            isPlaying: parts[5].lowercased() == "true",
            isPaused: parts[7].lowercased() == "true",
            elapsed: parseDouble(parts[4]),
            duration: parseDouble(parts[3]),
            source: .spotify
        )
    }

    private func fetchSpotifyArtwork(urlString: String?) async -> NSImage? {
        let resolvedURL: String?
        if let urlString, !urlString.isEmpty {
            resolvedURL = urlString
        } else {
            resolvedURL = runQueryScript(
                "tell application id \"com.spotify.client\" to artwork url of current track"
            )
        }

        guard let urlString = resolvedURL?.trimmingCharacters(in: .whitespacesAndNewlines),
              !urlString.isEmpty,
              let url = URL(string: urlString) else { return nil }

        if urlString == cachedArtworkURL, let cachedArtwork {
            return cachedArtwork
        }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .returnCacheDataElseLoad

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let image = NSImage(data: data) else { return nil }

        cachedArtworkURL = urlString
        return image
    }

    // MARK: - Apple Music

    private func fetchFromAppleMusic() -> NowPlayingInfo? {
        guard NSWorkspace.shared.runningApplications.contains(where: { $0.bundleIdentifier == "com.apple.Music" }) else {
            return nil
        }

        let delim = Self.fieldDelimiter
        let script = """
        tell application id "com.apple.Music"
            set ps to player state
            if ps is playing or ps is paused or ps is stopped then
                set trackName to name of current track
                set artistName to artist of current track
                set albumName to album of current track
                set trackId to persistent ID of current track
                set trackDuration to duration of current track
                set trackPosition to player position
                set isPlaying to (ps is playing)
                set isPaused to (ps is paused)
                return trackName & "\(delim)" & artistName & "\(delim)" & albumName & "\(delim)" & (trackDuration as string) & "\(delim)" & (trackPosition as string) & "\(delim)" & (isPlaying as string) & "\(delim)" & (isPaused as string) & "\(delim)" & trackId
            end if
        end tell
        """

        guard let result = runQueryScript(script),
              let parts = parseMediaFields(result, minimumCount: 8) else { return nil }

        return NowPlayingInfo(
            title: parts[0],
            artist: parts[1],
            album: parts[2],
            trackId: parts[7],
            artwork: nil,
            artworkURL: nil,
            isPlaying: parts[5].lowercased() == "true",
            isPaused: parts[6].lowercased() == "true",
            elapsed: parseDouble(parts[4]),
            duration: parseDouble(parts[3]),
            source: .appleMusic
        )
    }

    private func fetchAppleMusicArtwork() async -> NSImage? {
        let fileScript = """
        tell application id "com.apple.Music"
            try
                set artData to raw data of artwork 1 of current track
                set tmpPath to (POSIX path of (path to temporary items folder)) & "notchy_artwork.jpg"
                set fileRef to open for access (tmpPath as POSIX file) with write permission
                set eof fileRef to 0
                write artData to fileRef
                close access fileRef
                return tmpPath
            end try
        end tell
        """
        guard let path = runQueryScript(fileScript) else { return nil }
        return NSImage(contentsOfFile: path)
    }

    // MARK: - Script

    private func parseDouble(_ string: String) -> Double {
        Double(string.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    @discardableResult
    private func runQueryScript(_ source: String) -> String? {
        runScript(source, app: nil, reportErrors: false)
    }

    @discardableResult
    private func runControlScript(_ source: String, app: String) -> String? {
        runScript(source, app: app, reportErrors: true)
    }

    @discardableResult
    private func runScript(_ source: String, app: String?, reportErrors: Bool) -> String? {
        switch AppleScriptRunner.run(source) {
        case .success(let value):
            isAutomationDenied = false
            if reportErrors { lastError = nil }
            return value
        case .failure(let error):
            handleScriptFailure(error, app: app, reportErrors: reportErrors)
            return nil
        }
    }

    private func handleScriptFailure(_ error: AppleScriptRunner.ScriptError, app: String?, reportErrors: Bool) {
        switch error.code {
        case -1743, -1744:
            if reportErrors {
                lastError = "Tillåt Notchy under Systeminställningar → Integritet → Automation"
                isAutomationDenied = true
            }
        case -1728:
            break
        default:
            guard reportErrors else { return }
            guard !isBenignScriptMessage(error.message) else { return }
            if let app {
                lastError = "\(app): \(error.message)"
            } else {
                lastError = error.message
            }
        }
    }

    private func isBenignScriptMessage(_ message: String) -> Bool {
        let lower = message.lowercased()
        return lower.contains("tomt svar")
            || lower.contains("empty")
            || lower.contains("can't get current track")
            || lower.contains("kan inte hämta")
    }
}
