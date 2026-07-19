import Combine
import Foundation

@MainActor
final class PlaybackHistoryStore: ObservableObject {
    @Published private(set) var entries: [PlaybackHistoryEntry] = []
    @Published private(set) var persistenceError: String?

    private let fileURL: URL
    private let maxEntries: Int
    private var lastTrackIdentity: String?
    private var lastPosition = 0.0

    init(fileURL: URL? = nil, maxEntries: Int = 20_000) {
        self.fileURL = fileURL ?? Self.defaultFileURL
        self.maxEntries = max(maxEntries, 1)
        load()
    }

    func observe(_ snapshot: PlaybackSnapshot, at date: Date = Date()) {
        guard snapshot.phase == .playing, let track = snapshot.track else {
            if snapshot.phase == .idle || snapshot.phase == .unavailable {
                lastTrackIdentity = nil
                lastPosition = 0
            }
            return
        }

        let identity = Self.identity(for: track)
        let replayedFromBeginning = identity == lastTrackIdentity
            && lastPosition > max(30, track.duration * 0.5)
            && snapshot.position < 8

        defer {
            lastTrackIdentity = identity
            lastPosition = snapshot.position
        }

        guard identity != lastTrackIdentity || replayedFromBeginning else { return }

        entries.insert(
            PlaybackHistoryEntry(id: UUID(), playedAt: date, track: track),
            at: 0
        )
        if entries.count > maxEntries {
            entries.removeLast(entries.count - maxEntries)
        }
        persist()
    }

    func exportData() throws -> Data {
        try Self.encoder(prettyPrinted: true).encode(
            PlaybackHistoryArchive(version: PlaybackHistoryArchive.currentVersion, entries: entries)
        )
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let archive = try Self.decoder.decode(PlaybackHistoryArchive.self, from: data)
            guard archive.version == PlaybackHistoryArchive.currentVersion else {
                persistenceError = "Playback history uses an unsupported format."
                return
            }
            entries = Array(archive.entries.prefix(maxEntries))
        } catch {
            persistenceError = "Playback history could not be loaded."
        }
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let archive = PlaybackHistoryArchive(
                version: PlaybackHistoryArchive.currentVersion,
                entries: entries
            )
            try Self.encoder().encode(archive).write(to: fileURL, options: .atomic)
            persistenceError = nil
        } catch {
            persistenceError = "Playback history could not be saved."
        }
    }

    private static func identity(for track: Track) -> String {
        if let spotifyURI = track.spotifyURI { return spotifyURI }
        if let spotifyURL = track.spotifyURL { return spotifyURL.absoluteString }
        return [track.title, track.artist, track.album, String(Int(track.duration.rounded()))]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
            .joined(separator: "\u{1f}")
    }

    private static func encoder(prettyPrinted: Bool = false) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = prettyPrinted ? [.prettyPrinted, .sortedKeys] : []
        return encoder
    }

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private static var defaultFileURL: URL {
        let applicationSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return applicationSupport
            .appendingPathComponent("MenuMusic", isDirectory: true)
            .appendingPathComponent("playback-history.json")
    }
}
