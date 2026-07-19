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
