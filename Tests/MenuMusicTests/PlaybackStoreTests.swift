import Combine
import Foundation
import Testing
@testable import MenuMusic

private actor RecordingPlaybackProvider: PlaybackProvider {
    private(set) var volumes: [Double] = []
    private(set) var snapshotRequests = 0

    func availability() -> PlayerAvailability { .running }
    func snapshot() -> PlaybackSnapshot {
        snapshotRequests += 1
        return .idle
    }
    func playPause() {}
    func next() {}
    func previous() {}
    func seek(to seconds: TimeInterval) {}
    func setVolume(_ value: Double) { volumes.append(value) }
    func observations() -> ([Double], Int) { (volumes, snapshotRequests) }
}

@Test @MainActor func spotifyVolumeWriteDoesNotWaitForSnapshotRefresh() async {
    let provider = RecordingPlaybackProvider()
    let suite = "PlaybackStoreTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = PlaybackStore(provider: provider, defaults: defaults)

    await store.setSpotifyVolume(0.42)
    let observations = await provider.observations()

    #expect(observations.0 == [0.42])
    #expect(observations.1 == 0)
    #expect(store.snapshot.playerVolume == 0.42)
}

private actor ConstantPlaybackProvider: PlaybackProvider {
    private let value: PlaybackSnapshot
    private(set) var snapshotRequests = 0

    init(snapshot: PlaybackSnapshot) { value = snapshot }

    func availability() -> PlayerAvailability { .running }
    func snapshot() -> PlaybackSnapshot {
        snapshotRequests += 1
        return value
    }
    func playPause() {}
    func next() {}
    func previous() {}
    func seek(to seconds: TimeInterval) {}
    func setVolume(_ value: Double) {}
}

private final class ChangeCounter: @unchecked Sendable {
    var value = 0
}

@Test @MainActor func pollingUnchangedPlaybackDoesNotNotifyViews() async {
    let provider = ConstantPlaybackProvider(
        snapshot: PlaybackSnapshot(
            phase: .playing,
            track: Track(title: "Song", artist: "Artist", album: "Album", duration: 200),
            position: 12,
            playerVolume: 0.5,
            capabilities: .spotify
        )
    )
    let suite = "PlaybackStoreTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let historyURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("MenuMusicStoreTests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("history.json")
    defer { try? FileManager.default.removeItem(at: historyURL.deletingLastPathComponent()) }
    let store = PlaybackStore(
        provider: provider,
        defaults: defaults,
        history: PlaybackHistoryStore(fileURL: historyURL)
    )

    await store.requestAccess()
    await store.refresh()
    let counter = ChangeCounter()
    let cancellable = store.objectWillChange.sink { _ in counter.value += 1 }

    await store.refresh()
    await store.refresh()
    cancellable.cancel()

    #expect(store.phase == .playing)
    #expect(counter.value == 0)
}


@Test @MainActor func livePollingContinuesUntilTheLastViewCloses() async throws {
    let provider = ConstantPlaybackProvider(
        snapshot: PlaybackSnapshot(
            phase: .playing,
            track: Track(title: "Song", artist: "Artist", album: "Album", duration: 200),
            position: 12,
            playerVolume: 0.5,
            capabilities: .spotify
        )
    )
    let suite = "PlaybackStoreTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let historyURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("MenuMusicStoreTests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("history.json")
    defer { try? FileManager.default.removeItem(at: historyURL.deletingLastPathComponent()) }
    let store = PlaybackStore(
        provider: provider,
        defaults: defaults,
        history: PlaybackHistoryStore(fileURL: historyURL)
    )
    await store.requestAccess()
    store.start()
    store.beginLiveUpdates()
    store.beginLiveUpdates()
    defer {
        store.endLiveUpdates()
        store.endLiveUpdates()
    }
    try await Task.sleep(for: .milliseconds(200))
    store.endLiveUpdates()
    let beforeLivePoll = await provider.snapshotRequests
    try await Task.sleep(for: .milliseconds(1200))
    #expect(await provider.snapshotRequests > beforeLivePoll)

    store.endLiveUpdates()
    try await Task.sleep(for: .milliseconds(200))
    let afterClosing = await provider.snapshotRequests
    try await Task.sleep(for: .milliseconds(1200))
    #expect(await provider.snapshotRequests == afterClosing)
    #expect(store.history.entries.count == 1)
}
