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
