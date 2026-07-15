import Foundation

enum PlaybackPhase: String, Sendable, Equatable {
    case unavailable
    case permissionRequired
    case idle
    case paused
    case playing
    case transientError
}

enum PlayerAvailability: Sendable, Equatable {
    case notInstalled
    case notRunning
    case running
}

enum AutomationPermission: String, Sendable, Equatable {
    case notRequested
    case authorized
    case denied
}

struct PlayerCapabilities: Sendable, Equatable {
    var canPlayPause = false
    var canSkip = false
    var canSeek = false
    var canReadPlayerVolume = false
    var canSetPlayerVolume = false
    var canLoadArtwork = false

    static let spotify = PlayerCapabilities(
        canPlayPause: true,
        canSkip: true,
        canSeek: true,
        canReadPlayerVolume: true,
        canSetPlayerVolume: true,
        canLoadArtwork: true
    )
}

struct Track: Sendable, Equatable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var artworkURL: URL?
}

struct PlaybackSnapshot: Sendable, Equatable {
    var phase: PlaybackPhase
    var track: Track?
    var position: TimeInterval
    var playerVolume: Double
    var capabilities: PlayerCapabilities

    static let idle = PlaybackSnapshot(
        phase: .idle,
        track: nil,
        position: 0,
        playerVolume: 0,
        capabilities: .spotify
    )
}

struct SystemAudioSnapshot: Sendable, Equatable {
    var deviceName: String
    var volume: Double
    var isMuted: Bool
    var canReadVolume: Bool
    var canSetVolume: Bool
    var canMute: Bool

    static let unavailable = SystemAudioSnapshot(
        deviceName: "Mac output",
        volume: 0,
        isMuted: false,
        canReadVolume: false,
        canSetVolume: false,
        canMute: false
    )
}

enum PreferredVolumeTarget: String, CaseIterable, Identifiable, Sendable {
    case spotify
    case macOutput

    var id: Self { self }
    var label: String { self == .spotify ? "Spotify" : "Mac output" }
}

enum PlaybackProviderError: LocalizedError, Sendable, Equatable {
    case permissionDenied
    case notRunning
    case notResponding
    case malformedResponse
    case commandFailed(Int)

    var errorDescription: String? {
        switch self {
        case .permissionDenied: "Automation permission was denied."
        case .notRunning: "Spotify is not running."
        case .notResponding: "Spotify is not responding."
        case .malformedResponse: "Spotify returned an unexpected response."
        case .commandFailed: "The command could not be completed."
        }
    }
}

protocol PlaybackProvider: Sendable {
    func availability() async -> PlayerAvailability
    func snapshot() async throws -> PlaybackSnapshot
    func playPause() async throws
    func next() async throws
    func previous() async throws
    func seek(to seconds: TimeInterval) async throws
    func setVolume(_ value: Double) async throws
}
