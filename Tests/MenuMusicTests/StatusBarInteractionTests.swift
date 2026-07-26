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
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: -3, isPrecise: false) == -0.01)
    #expect(accumulator.spotifyVolumeDelta(verticalDelta: 70, isPrecise: false) == 0.01)
}

@Test func collapsesLinearMouseDecayBurstIntoOnePercent() {
    let accumulator = StatusBarScrollAccumulator()
    let capturedDeltas = [7.0, 7, 7, 7, 5, 5, 5, 4, 4, 4, 3, 3, 3, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1]
    var total = 0.0

    for delta in capturedDeltas {
        total += accumulator.syntheticWheelVolumeDelta(verticalDelta: delta)
    }

    #expect(abs(total - StatusBarScroll.volumeStep) < 0.000_000_1)
    #expect(accumulator.syntheticWheelVolumeDelta(verticalDelta: -7) == -StatusBarScroll.volumeStep / 27)
}

@Test func presentsFractionalLinearMouseInputOptimistically() {
    let fraction = StatusBarScroll.volumeStep / StatusBarScroll.linearMouseEventsPerStep

    #expect(StatusBarScroll.optimisticDisplayVolume(target: fraction, delta: fraction) == 0.01)
    #expect(StatusBarScroll.optimisticDisplayVolume(target: 0.01, delta: fraction) == 0.01)
    #expect(StatusBarScroll.optimisticDisplayVolume(target: 0.01 + fraction, delta: fraction) == 0.02)
    #expect(StatusBarScroll.optimisticDisplayVolume(target: 1 - fraction, delta: -fraction) == 0.99)
    #expect(StatusBarScroll.optimisticDisplayVolume(target: 0.99, delta: -fraction) == 0.99)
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

@Test func mapsOneInwardPinchToOnePlaybackToggle() {
    var accumulator = StatusBarPinchAccumulator()

    #expect(accumulator.interaction(magnification: 0.2) == nil)
    accumulator.resetGesture()
    #expect(accumulator.interaction(magnification: -0.03) == nil)
    #expect(accumulator.interaction(magnification: -0.03) == nil)
    #expect(accumulator.interaction(magnification: -0.02) == .playPause)
    #expect(accumulator.interaction(magnification: -0.2) == nil)

    accumulator.resetGesture()

    #expect(accumulator.interaction(magnification: -0.08) == .playPause)
}

@Test func requiresNetInwardMagnificationBeforeTogglingPlayback() {
    var accumulator = StatusBarPinchAccumulator()

    #expect(accumulator.interaction(magnification: 0.1) == nil)
    #expect(accumulator.interaction(magnification: -0.08) == nil)
    #expect(accumulator.interaction(magnification: -0.1) == .playPause)

    accumulator.resetGesture()
    #expect(accumulator.interaction(magnification: -0.05) == nil)
    accumulator.resetGesture()
    #expect(accumulator.interaction(magnification: -0.03) == nil)
}
