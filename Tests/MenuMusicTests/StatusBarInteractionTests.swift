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

@Test func capsMouseWheelEventAtOnePercent() {
    var accumulator = StatusBarScrollAccumulator()
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 1, isPrecise: false) == 0.01)
    accumulator.resetGesture()
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: -3, isPrecise: false) == -0.01)
    accumulator.resetGesture()
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 70, isPrecise: false) == 0.01)
}

@Test func capsSyntheticMouseWheelBurstAtOnePercent() {
    var accumulator = StatusBarScrollAccumulator()
    var total = 0.0

    for _ in 0..<27 {
        total += accumulator.spotifyVolumeDelta(verticalDelta: 1, isPrecise: false)
    }

    #expect(total == StatusBarScroll.volumeStep)
}

@Test func accumulatesTrackpadScrollIntoOnePercentSteps() {
    var accumulator = StatusBarScrollAccumulator()
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 4, isPrecise: true) == 0)
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 5, isPrecise: true) == 0)
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 1, isPrecise: true) == 0.01)
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 20, isPrecise: true) == 0.02)
}

@Test func mapsOneHorizontalTrackpadGestureToOneNavigation() {
    var accumulator = StatusBarScrollAccumulator()
    #expect(accumulator.navigationInteraction(horizontalDelta: 20) == nil)
    #expect(accumulator.navigationInteraction(horizontalDelta: 20) == .next)
    #expect(accumulator.navigationInteraction(horizontalDelta: 80) == nil)
    accumulator.resetGesture()
    #expect(accumulator.navigationInteraction(horizontalDelta: -40) == .previous)
}

@Test func mapsNativeSwipeDirectionToMouseButtonNavigation() {
    #expect(StatusBarScroll.navigationInteraction(forSwipeDeltaX: -1) == .previous)
    #expect(StatusBarScroll.navigationInteraction(forSwipeDeltaX: 1) == .next)
}
