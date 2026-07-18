import Testing
@testable import MenuMusic

@Test func mapsStandardMouseButtonsToMenuCommands() {
    #expect(StatusBarInteraction.resolve(buttonNumber: 0) == .togglePopover)
    #expect(StatusBarInteraction.resolve(buttonNumber: 1) == .showContextMenu)
    #expect(StatusBarInteraction.resolve(buttonNumber: 2) == .playPause)
    #expect(StatusBarInteraction.resolve(buttonNumber: 3) == .previous)
    #expect(StatusBarInteraction.resolve(buttonNumber: 4) == .next)
}

@Test func ignoresUnknownMouseButtons() {
    #expect(StatusBarInteraction.resolve(buttonNumber: 8) == .ignored)
}

@Test func mapsMouseWheelToFivePercentSpotifyVolumeSteps() {
    #expect(StatusBarScroll.spotifyVolumeDelta(verticalDelta: 1, horizontalDelta: 0, isPrecise: false) == 0.05)
    #expect(StatusBarScroll.spotifyVolumeDelta(verticalDelta: -1, horizontalDelta: 0, isPrecise: false) == -0.05)
}

@Test func mapsTrackpadScrollProportionallyAndCapsEachEvent() {
    let gentle = StatusBarScroll.spotifyVolumeDelta(verticalDelta: 2, horizontalDelta: 0, isPrecise: true)
    #expect(abs(gentle - 0.02) < 0.000_001)
    #expect(StatusBarScroll.spotifyVolumeDelta(verticalDelta: 20, horizontalDelta: 0, isPrecise: true) == 0.05)
    #expect(StatusBarScroll.spotifyVolumeDelta(verticalDelta: -20, horizontalDelta: 0, isPrecise: true) == -0.05)
}

@Test func ignoresHorizontalStatusBarScroll() {
    #expect(StatusBarScroll.spotifyVolumeDelta(verticalDelta: 1, horizontalDelta: 3, isPrecise: true) == 0)
}
