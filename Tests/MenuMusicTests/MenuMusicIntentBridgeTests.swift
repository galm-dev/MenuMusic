import Foundation
import Testing
@testable import MenuMusic

private actor IntentRecordingPlaybackProvider: PlaybackProvider {
    enum Command: Equatable {
        case playPause
        case next
        case previous
        case volume(Double)
    }

    var availabilityValue: PlayerAvailability = .running
    var snapshotValue = PlaybackSnapshot(
        phase: .playing,
        track: Track(
            title: "Test Song",
            artist: "Test Artist",
            album: "Test Album",
            duration: 180,
            artworkURL: nil,
            spotifyURI: "spotify:track:test",
            spotifyURL: URL(string: "https://open.spotify.com/track/test")
        ),
        position: 12,
        playerVolume: 0.5,
        capabilities: .spotify
    )
    private(set) var commands: [Command] = []

    func availability() -> PlayerAvailability { availabilityValue }
    func snapshot() -> PlaybackSnapshot { snapshotValue }
    func playPause() { commands.append(.playPause) }
    func next() { commands.append(.next) }
    func previous() { commands.append(.previous) }
    func seek(to seconds: TimeInterval) {}
    func setVolume(_ value: Double) { commands.append(.volume(value)) }
    func recordedCommands() -> [Command] { commands }
}

@Test @MainActor func intentBridgeRoutesPlaybackAndVolumeCommands() async {
    let provider = IntentRecordingPlaybackProvider()
    let suite = "MenuMusicIntentBridgeTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.set(AutomationPermission.authorized.rawValue, forKey: "automationPermission")
    defer { defaults.removePersistentDomain(forName: suite) }
    let history = isolatedIntentHistoryStore()
    let store = PlaybackStore(provider: provider, defaults: defaults, history: history)
    let bridge = MenuMusicIntentBridge()
    bridge.configure(store: store)

    let playPauseOutcome = await bridge.playPause()
    let nextOutcome = await bridge.next()
    let previousOutcome = await bridge.previous()
    let volumeOutcome = await bridge.setSpotifyVolume(percent: 42)
    let commands = await provider.recordedCommands()

    #expect(playPauseOutcome == .success)
    #expect(nextOutcome == .success)
    #expect(previousOutcome == .success)
    #expect(volumeOutcome == .success)
    #expect(commands == [.playPause, .next, .previous, .volume(0.42)])
}

@Test @MainActor func intentBridgeReportsSpotifyNotRunning() async {
    let provider = IntentRecordingPlaybackProvider()
    await provider.setAvailability(.notRunning)
    let suite = "MenuMusicIntentBridgeTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.set(AutomationPermission.authorized.rawValue, forKey: "automationPermission")
    defer { defaults.removePersistentDomain(forName: suite) }
    let history = isolatedIntentHistoryStore()
    let store = PlaybackStore(provider: provider, defaults: defaults, history: history)
    let bridge = MenuMusicIntentBridge()
    bridge.configure(store: store)

    let outcome = await bridge.next()
    let commands = await provider.recordedCommands()

    #expect(outcome == .spotifyNotRunning)
    #expect(commands.isEmpty)
}

private extension IntentRecordingPlaybackProvider {
    func setAvailability(_ value: PlayerAvailability) {
        availabilityValue = value
    }
}

@MainActor
private func isolatedIntentHistoryStore() -> PlaybackHistoryStore {
    let fileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("MenuMusicIntentBridgeTests-\(UUID().uuidString).json")
    return PlaybackHistoryStore(fileURL: fileURL)
}
