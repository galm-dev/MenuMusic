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
    case unknown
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

struct Track: Sendable, Equatable, Codable {
    var title: String
    var artist: String
    var album: String
    var duration: TimeInterval
    var artworkURL: URL?
    var spotifyURI: String?
    var spotifyURL: URL?

    var preferredSpotifyURL: URL? {
        spotifyURI.flatMap(URL.init(string:)) ?? spotifyURL
    }
}

struct SpotifyItemReference: Sendable, Equatable {
    let uri: String
    let webURL: URL

    init?(rawValue: String) {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }

        if value.hasPrefix("spotify:") {
            let components = value.split(separator: ":", omittingEmptySubsequences: false)
            guard components.count == 3,
                  components[0] == "spotify",
                  !components[1].isEmpty,
                  !components[2].isEmpty,
                  let webURL = URL(string: "https://open.spotify.com/\(components[1])/\(components[2])") else {
                return nil
            }
            uri = value
            self.webURL = webURL
            return
        }

        guard let url = URL(string: value),
              url.scheme == "https",
              url.host == "open.spotify.com" else { return nil }
        let components = url.pathComponents.filter { $0 != "/" }
        guard let itemIndex = components.firstIndex(where: { $0 == "track" || $0 == "episode" }),
              components.indices.contains(itemIndex + 1) else { return nil }
        let itemType = components[itemIndex]
        let itemID = components[itemIndex + 1]
        guard !itemID.isEmpty,
              let webURL = URL(string: "https://open.spotify.com/\(itemType)/\(itemID)") else { return nil }
        uri = "spotify:\(itemType):\(itemID)"
        self.webURL = webURL
    }
}

enum TrackCopyField: String, CaseIterable, Identifiable, Sendable {
    case title
    case artist
    case titleAndArtist
    case album
    case link

    var id: Self { self }

    var label: String {
        switch self {
        case .title: "Copy Title"
        case .artist: "Copy Artist"
        case .titleAndArtist: "Copy Song & Artist"
        case .album: "Copy Album"
        case .link: "Copy Spotify Link"
        }
    }

    var confirmation: String {
        switch self {
        case .title: "Title copied"
        case .artist: "Artist copied"
        case .titleAndArtist: "Song and artist copied"
        case .album: "Album copied"
        case .link: "Spotify link copied"
        }
    }

    func value(for track: Track) -> String? {
        let value = switch self {
        case .title:
            track.title
        case .artist:
            track.artist
        case .titleAndArtist:
            track.artist.isEmpty ? track.title : "\(track.title) — \(track.artist)"
        case .album:
            track.album
        case .link:
            track.spotifyURL?.absoluteString ?? track.spotifyURI ?? ""
        }
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedValue.isEmpty ? nil : trimmedValue
    }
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
