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
