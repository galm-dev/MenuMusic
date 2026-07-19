import Foundation

struct PlaybackHistoryEntry: Codable, Identifiable, Sendable, Equatable {
    let id: UUID
    let playedAt: Date
    let track: Track
}

struct PlaybackHistoryArchive: Codable, Sendable, Equatable {
    let version: Int
    var entries: [PlaybackHistoryEntry]

    static let currentVersion = 1
}
