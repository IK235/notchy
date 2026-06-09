import XCTest
@testable import Notchy

final class NowPlayingInfoTests: XCTestCase {
    func testTrackKeyUsesTrackIdWhenAvailable() {
        var info = NowPlayingInfo()
        info.source = .spotify
        info.trackId = "abc123"
        info.title = "Old Title"
        XCTAssertEqual(info.trackKey, "spotify|abc123")
    }

    func testCollapsedTrackLineWithArtist() {
        var info = NowPlayingInfo()
        info.source = .spotify
        info.title = "Song"
        info.artist = "Artist"
        XCTAssertEqual(info.collapsedTrackLine, "Song — Artist")
    }

    func testCollapsedTrackLineWithoutArtist() {
        var info = NowPlayingInfo()
        info.source = .appleMusic
        info.title = "Song"
        info.artist = ""
        XCTAssertEqual(info.collapsedTrackLine, "Song")
    }

    func testCollapsedTrackLineNoSource() {
        XCTAssertEqual(NowPlayingInfo().collapsedTrackLine, "Ingen musik")
    }

    func testProgressClamped() {
        var info = NowPlayingInfo()
        info.duration = 100
        info.elapsed = 150
        XCTAssertEqual(info.progress, 1)
    }
}

final class RepeatModeTests: XCTestCase {
    func testRepeatModeIcons() {
        XCTAssertEqual(RepeatMode.off.iconName, "repeat")
        XCTAssertEqual(RepeatMode.one.iconName, "repeat.1")
        XCTAssertTrue(RepeatMode.all.isActive)
        XCTAssertFalse(RepeatMode.off.isActive)
    }
}

final class NotchyNotificationTests: XCTestCase {
    func testPreviewPrefersBody() {
        let note = NotchyNotification(
            id: "1",
            title: "Title",
            body: "Body",
            appName: "App",
            date: Date()
        )
        XCTAssertEqual(note.preview, "Body")
    }

    func testPreviewFallsBackToTitle() {
        let note = NotchyNotification(
            id: "1",
            title: "Title",
            body: "",
            appName: "App",
            date: Date()
        )
        XCTAssertEqual(note.preview, "Title")
    }
}

final class UpdateCheckerTests: XCTestCase {
    @MainActor
    func testVersionComparison() {
        let checker = UpdateChecker()
        XCTAssertTrue(checker.isNewer("0.5.0", than: "0.4.0"))
        XCTAssertFalse(checker.isNewer("0.4.0", than: "0.5.0"))
        XCTAssertFalse(checker.isNewer("0.5.0", than: "0.5.0"))
    }
}

final class UserPreferencesTests: XCTestCase {
    @MainActor
    func testDisabledModeCanBeReEnabled() {
        let prefs = UserPreferences()
        prefs.setEnabled(false, for: .weather)
        XCTAssertFalse(prefs.isEnabled(.weather))
        prefs.setEnabled(true, for: .weather)
        XCTAssertTrue(prefs.isEnabled(.weather))
    }
}
