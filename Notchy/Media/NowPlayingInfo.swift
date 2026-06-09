import AppKit

struct NowPlayingInfo: Equatable {
    var title: String = "Ingen musik spelas"
    var artist: String = "Öppna Apple Music eller Spotify"
    var album: String = ""
    var trackId: String = ""
    var artwork: NSImage?
    var artworkURL: String?
    var isPlaying: Bool = false
    var isPaused: Bool = false
    var elapsed: TimeInterval = 0
    var duration: TimeInterval = 0
    var source: MediaSource = .none

    var trackKey: String {
        if !trackId.isEmpty {
            return "\(sourceIdentity)|\(trackId)"
        }
        return "\(sourceIdentity)|\(title)|\(artist)|\(album)"
    }

    private var sourceIdentity: String {
        switch source {
        case .none: "none"
        case .appleMusic: "appleMusic"
        case .spotify: "spotify"
        case .other(let bundleID): bundleID
        }
    }

    /// Titel + artist för ihopfälld notch.
    func collapsedTrackLine(style: CollapsedMusicStyle) -> String {
        guard source != .none else { return "Ingen musik" }
        switch style {
        case .titleOnly:
            return title
        case .titleAndArtist:
            let trimmedArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmedArtist.isEmpty { return title }
            return "\(title) — \(trimmedArtist)"
        }
    }

    /// Bakåtkompatibilitet.
    var collapsedTrackLine: String {
        collapsedTrackLine(style: .titleAndArtist)
    }

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(elapsed / duration, 0), 1)
    }

    var elapsedFormatted: String {
        Self.formatTime(elapsed)
    }

    var durationFormatted: String {
        Self.formatTime(duration)
    }

    static func == (lhs: NowPlayingInfo, rhs: NowPlayingInfo) -> Bool {
        lhs.title == rhs.title
            && lhs.artist == rhs.artist
            && lhs.album == rhs.album
            && lhs.trackId == rhs.trackId
            && lhs.artworkURL == rhs.artworkURL
            && lhs.isPlaying == rhs.isPlaying
            && lhs.isPaused == rhs.isPaused
            && lhs.elapsed == rhs.elapsed
            && lhs.duration == rhs.duration
            && lhs.source == rhs.source
    }

    private static func formatTime(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

enum MediaSource: Equatable {
    case none
    case appleMusic
    case spotify
    case other(String)

    var displayName: String {
        switch self {
        case .none: return "Ingen"
        case .appleMusic: return "Apple Music"
        case .spotify: return "Spotify"
        case .other(let bundleID):
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
               let bundle = Bundle(url: url),
               let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String {
                return name
            }
            return bundleID.split(separator: ".").last.map(String.init) ?? "Mediaspelare"
        }
    }

    var canControlPlayback: Bool {
        switch self {
        case .appleMusic, .spotify: true
        case .none, .other: false
        }
    }
}
