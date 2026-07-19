import Foundation
import Testing
@testable import MenuMusic

@Test func spotifyCapabilitiesAreExplicit() {
    #expect(PlayerCapabilities.spotify.canPlayPause)
    #expect(PlayerCapabilities.spotify.canSeek)
    #expect(PlayerCapabilities.spotify.canSetPlayerVolume)
}

@Test func preferredVolumeTargetDoesNotImplicitlyFallback() {
    #expect(PreferredVolumeTarget.spotify.label == "Spotify")
    #expect(PreferredVolumeTarget.macOutput.label == "Mac output")
    #expect(PreferredVolumeTarget.spotify != .macOutput)
}

@Test func spotifyParsesLocalizedDecimalPosition() {
    #expect(SpotifyPlaybackProvider.parseNumber("59,686000823975") == 59.686000823975)
    #expect(SpotifyPlaybackProvider.parseNumber("59.686000823975") == 59.686000823975)
}

@Test func spotifyReferenceNormalizesURIAndWebURL() {
    let reference = SpotifyItemReference(rawValue: "spotify:track:abc123")

    #expect(reference?.uri == "spotify:track:abc123")
    #expect(reference?.webURL.absoluteString == "https://open.spotify.com/track/abc123")
}

@Test func spotifyReferenceNormalizesLocalizedWebURL() {
    let reference = SpotifyItemReference(rawValue: "https://open.spotify.com/intl-pt/track/xyz789?si=ignored")

    #expect(reference?.uri == "spotify:track:xyz789")
    #expect(reference?.webURL.absoluteString == "https://open.spotify.com/track/xyz789")
}

@Test func trackCopyFieldsProduceStablePayloads() {
    let track = Track(
        title: "Song",
        artist: "Artist",
        album: "Album",
        duration: 180,
        artworkURL: nil,
        spotifyURI: "spotify:track:abc123",
        spotifyURL: URL(string: "https://open.spotify.com/track/abc123")
    )

    #expect(TrackCopyField.title.value(for: track) == "Song")
    #expect(TrackCopyField.artist.value(for: track) == "Artist")
    #expect(TrackCopyField.titleAndArtist.value(for: track) == "Song — Artist")
    #expect(TrackCopyField.album.value(for: track) == "Album")
    #expect(TrackCopyField.link.value(for: track) == "https://open.spotify.com/track/abc123")
}

@Test @MainActor func playbackHistoryIgnoresPollingDuplicatesAndPersists() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let fileURL = directory.appendingPathComponent("history.json")
    defer { try? FileManager.default.removeItem(at: directory) }
    let history = PlaybackHistoryStore(fileURL: fileURL)
    let reference = SpotifyItemReference(rawValue: "spotify:track:abc123")!
    let track = Track(
        title: "Song",
        artist: "Artist",
        album: "Album",
        duration: 180,
        artworkURL: nil,
        spotifyURI: reference.uri,
        spotifyURL: reference.webURL
    )
    let snapshot = PlaybackSnapshot(
        phase: .playing,
        track: track,
        position: 12,
        playerVolume: 0.5,
        capabilities: .spotify
    )

    history.observe(snapshot, at: Date(timeIntervalSince1970: 100))
    history.observe(snapshot, at: Date(timeIntervalSince1970: 101))

    #expect(history.entries.count == 1)
    #expect(history.entries[0].track == track)

    var nextTrack = track
    nextTrack.title = "Next Song"
    nextTrack.spotifyURI = "spotify:track:def456"
    nextTrack.spotifyURL = URL(string: "https://open.spotify.com/track/def456")
    var nextSnapshot = snapshot
    nextSnapshot.track = nextTrack
    nextSnapshot.position = 3
    history.observe(nextSnapshot, at: Date(timeIntervalSince1970: 102))

    #expect(history.entries.map(\.track.title) == ["Next Song", "Song"])
    #expect(PlaybackHistoryStore(fileURL: fileURL).entries == history.entries)
}

@Test @MainActor func miniPlayerPresentationPreferencesPersist() {
    let suite = "MiniPlayerPresentationStateTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    let state = MiniPlayerPresentationState(defaults: defaults)
    state.isExpanded = true
    state.isPinned = true
    state.saveExpandedSize(CGSize(width: 444, height: 333))

    let restored = MiniPlayerPresentationState(defaults: defaults)
    #expect(restored.isExpanded)
    #expect(restored.isPinned)
    #expect(restored.expandedSize.width == 444)
    #expect(restored.expandedSize.height == 333)
}
