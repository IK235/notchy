import AppKit
import Foundation

/// Läser systemets Now Playing via MediaRemote (privat framework).
enum MediaRemoteClient {
    struct Snapshot {
        var title: String
        var artist: String
        var album: String
        var bundleID: String
        var isPlaying: Bool
        var artwork: NSImage?
    }

    private typealias GetNowPlayingInfo = @convention(c) (
        DispatchQueue,
        @escaping (CFDictionary?) -> Void
    ) -> Void

    private typealias GetNowPlayingApplicationPID = @convention(c) (
        DispatchQueue,
        @escaping (Int32) -> Void
    ) -> Void

    static func fetchSnapshot() -> Snapshot? {
        guard let handle = dlopen(
            "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
            RTLD_LAZY
        ) else { return nil }

        defer { dlclose(handle) }

        guard
            let infoSymbol = dlsym(handle, "MRMediaRemoteGetNowPlayingInfo"),
            let pidSymbol = dlsym(handle, "MRMediaRemoteGetNowPlayingApplicationPID")
        else { return nil }

        let getInfo = unsafeBitCast(infoSymbol, to: GetNowPlayingInfo.self)
        let getPID = unsafeBitCast(pidSymbol, to: GetNowPlayingApplicationPID.self)

        var infoDict: CFDictionary?
        let infoGroup = DispatchGroup()
        infoGroup.enter()
        getInfo(DispatchQueue.global(qos: .userInitiated)) { dict in
            infoDict = dict
            infoGroup.leave()
        }
        infoGroup.wait()

        guard let info = infoDict as? [String: Any] else { return nil }

        let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String
            ?? info["title"] as? String
            ?? ""
        let artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String
            ?? info["artist"] as? String
            ?? ""
        let album = info["kMRMediaRemoteNowPlayingInfoAlbum"] as? String
            ?? info["album"] as? String
            ?? ""

        guard !title.isEmpty else { return nil }

        var pid: Int32 = 0
        let pidGroup = DispatchGroup()
        pidGroup.enter()
        getPID(DispatchQueue.global(qos: .userInitiated)) { value in
            pid = value
            pidGroup.leave()
        }
        pidGroup.wait()

        var bundleID = ""
        if pid > 0, let app = NSRunningApplication(processIdentifier: pid) {
            bundleID = app.bundleIdentifier ?? ""
        }

        let rate = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
        let isPlaying = rate > 0

        var artwork: NSImage?
        if let data = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data {
            artwork = NSImage(data: data)
        }

        return Snapshot(
            title: title,
            artist: artist,
            album: album,
            bundleID: bundleID,
            isPlaying: isPlaying,
            artwork: artwork
        )
    }

    static func toNowPlayingInfo(_ snapshot: Snapshot) -> NowPlayingInfo {
        let source: MediaSource
        switch snapshot.bundleID {
        case "com.spotify.client": source = .spotify
        case "com.apple.Music": source = .appleMusic
        default: source = .other(snapshot.bundleID)
        }

        return NowPlayingInfo(
            title: snapshot.title,
            artist: snapshot.artist,
            album: snapshot.album,
            trackId: snapshot.bundleID,
            artwork: snapshot.artwork,
            artworkURL: nil,
            isPlaying: snapshot.isPlaying,
            isPaused: !snapshot.isPlaying,
            elapsed: 0,
            duration: 0,
            source: source
        )
    }
}
