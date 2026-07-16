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
