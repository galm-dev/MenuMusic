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
    static let volumeStep = 0.01
    static let linearMouseEventsPerStep = 27.0
    static let precisePointsPerStep = 10.0
    static let navigationThreshold = 40.0

    static func optimisticDisplayVolume(target: Double, delta: Double) -> Double {
        let percent = min(max(target, 0), 1) * 100
        let epsilon = 0.000_000_1
        let optimisticPercent = delta > 0
            ? ceil(percent - epsilon)
            : floor(percent + epsilon)
        return min(max(optimisticPercent, 0), 100) / 100
    }

    static func navigationInteraction(forSwipeDeltaX delta: Double) -> StatusBarInteraction? {
        guard delta != 0 else { return nil }
        return delta < 0 ? .previous : .next
    }
}

struct StatusBarScrollAccumulator {
    private var preciseVerticalRemainder = 0.0
    private var horizontalDistance = 0.0
    private var didNavigate = false

    mutating func resetGesture() {
        preciseVerticalRemainder = 0
        horizontalDistance = 0
        didNavigate = false
    }

    mutating func spotifyVolumeDelta(verticalDelta: Double, isPrecise: Bool) -> Double {
        guard verticalDelta != 0 else { return 0 }
        if !isPrecise {
            return (verticalDelta > 0 ? 1 : -1) * StatusBarScroll.volumeStep
        }

        preciseVerticalRemainder += verticalDelta
        let completedSteps = Int(preciseVerticalRemainder / StatusBarScroll.precisePointsPerStep)
        preciseVerticalRemainder -= Double(completedSteps) * StatusBarScroll.precisePointsPerStep
        return Double(completedSteps) * StatusBarScroll.volumeStep
    }

    func syntheticWheelVolumeDelta(verticalDelta: Double) -> Double {
        guard verticalDelta != 0 else { return 0 }
        let direction = verticalDelta > 0 ? 1.0 : -1.0
        return direction * StatusBarScroll.volumeStep / StatusBarScroll.linearMouseEventsPerStep
    }

    mutating func navigationInteraction(horizontalDelta: Double) -> StatusBarInteraction? {
        guard !didNavigate, horizontalDelta != 0 else { return nil }
        horizontalDistance += horizontalDelta
        guard abs(horizontalDistance) >= StatusBarScroll.navigationThreshold else { return nil }
        didNavigate = true
        return horizontalDistance < 0 ? .previous : .next
    }
}

struct StatusBarPinchAccumulator {
    private static let threshold = 0.08
    private var netMagnification = 0.0
    private var didTogglePlayback = false

    mutating func resetGesture() {
        netMagnification = 0
        didTogglePlayback = false
    }

    mutating func interaction(magnification: Double) -> StatusBarInteraction? {
        guard !didTogglePlayback else { return nil }
        netMagnification += magnification
        guard netMagnification <= -Self.threshold else { return nil }
        didTogglePlayback = true
        return .playPause
    }
}
