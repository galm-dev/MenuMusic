import Foundation

enum LocalAutomationAction: String, CaseIterable, Codable, Identifiable, Sendable {
    case pauseSpotify
    case setSpotifyVolume

    var id: Self { self }

    var label: String {
        switch self {
        case .pauseSpotify: L10n.string("Pause Spotify")
        case .setSpotifyVolume: L10n.string("Lower Spotify volume")
        }
    }
}

struct LocalAutomationConfiguration: Codable, Equatable, Sendable {
    var scheduleEnabled = false
    var startMinute = 22 * 60
    var endMinute = 7 * 60
    var action: LocalAutomationAction = .pauseSpotify
    var targetVolumePercent = 20

    func contains(minuteOfDay: Int) -> Bool {
        guard scheduleEnabled, startMinute != endMinute else { return false }
        if startMinute < endMinute {
            return minuteOfDay >= startMinute && minuteOfDay < endMinute
        }
        return minuteOfDay >= startMinute || minuteOfDay < endMinute
    }
}

struct LocalAutomationRestorePoint: Codable, Equatable, Sendable {
    let action: LocalAutomationAction
    let wasPlaying: Bool
    let previousVolume: Double
    let appliedVolume: Double?
}
