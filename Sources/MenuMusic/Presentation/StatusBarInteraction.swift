import Foundation

enum StatusBarInteraction: Equatable, Sendable {
    case togglePopover
    case showContextMenu
    case playPause
    case previous
    case next
    case ignored

    static func resolve(buttonNumber: Int) -> StatusBarInteraction {
        switch buttonNumber {
        case 0: .togglePopover
        case 1: .showContextMenu
        case 2: .playPause
        // AppKit uses zero-based numbering: physical mouse buttons 4 and 5
        // arrive as buttonNumber 3 and 4 on standard drivers.
        case 3: .previous
        case 4: .next
        default: .ignored
        }
    }
}

enum StatusBarScroll {
    private static let wheelStep = 0.05
    private static let preciseScale = 0.01
    private static let maximumPreciseStep = 0.05

    static func spotifyVolumeDelta(
        verticalDelta: Double,
        horizontalDelta: Double,
        isPrecise: Bool
    ) -> Double {
        guard verticalDelta != 0, abs(verticalDelta) > abs(horizontalDelta) else { return 0 }
        guard isPrecise else { return verticalDelta > 0 ? wheelStep : -wheelStep }
        return min(max(verticalDelta * preciseScale, -maximumPreciseStep), maximumPreciseStep)
    }
}
