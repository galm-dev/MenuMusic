import Foundation
import Testing
@testable import MenuMusic

private actor AutomationRecordingPlaybackProvider: PlaybackProvider {
    enum Command: Equatable {
        case playPause
        case volume(Double)
    }

    private var snapshotValue: PlaybackSnapshot
    private(set) var commands: [Command] = []

    init(phase: PlaybackPhase = .playing, volume: Double = 0.64) {
        snapshotValue = PlaybackSnapshot(
            phase: phase,
            track: nil,
            position: 0,
            playerVolume: volume,
            capabilities: .spotify
        )
    }

    func availability() -> PlayerAvailability { .running }
    func snapshot() -> PlaybackSnapshot { snapshotValue }

    func playPause() {
        commands.append(.playPause)
        snapshotValue.phase = snapshotValue.phase == .playing ? .paused : .playing
    }

    func next() {}
    func previous() {}
    func seek(to seconds: TimeInterval) {}

    func setVolume(_ value: Double) {
        commands.append(.volume(value))
        snapshotValue.playerVolume = value
    }

    func simulateUserVolume(_ value: Double) {
        snapshotValue.playerVolume = value
    }

    func recordedCommands() -> [Command] { commands }
}

@Test func overnightScheduleUsesHalfOpenInterval() {
    let configuration = LocalAutomationConfiguration(
        scheduleEnabled: true,
        startMinute: 22 * 60,
        endMinute: 7 * 60,
        action: .pauseSpotify,
        targetVolumePercent: 20
    )

    #expect(configuration.contains(minuteOfDay: 23 * 60))
    #expect(configuration.contains(minuteOfDay: 6 * 60 + 59))
    #expect(!configuration.contains(minuteOfDay: 7 * 60))
    #expect(!configuration.contains(minuteOfDay: 12 * 60))
}

@Test @MainActor func quietModeRestoresOnlyTheVolumeItApplied() async {
    let provider = AutomationRecordingPlaybackProvider(volume: 0.64)
    let suite = "LocalAutomationControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.set(AutomationPermission.authorized.rawValue, forKey: "automationPermission")
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = PlaybackStore(
        provider: provider,
        defaults: defaults,
        history: isolatedAutomationHistoryStore()
    )
    let controller = LocalAutomationController(store: store, defaults: defaults, runsScheduler: false)
    controller.setAction(.setSpotifyVolume)
    controller.setTargetVolumePercent(20)

    #expect(await controller.setShortcutActive(true) == .success)
    #expect(controller.isActive)
    #expect(await provider.recordedCommands() == [.volume(0.2)])

    #expect(await controller.setShortcutActive(false) == .success)
    #expect(!controller.isActive)
    #expect(await provider.recordedCommands() == [.volume(0.2), .volume(0.64)])
}

@Test @MainActor func quietModePreservesManualVolumeChanges() async {
    let provider = AutomationRecordingPlaybackProvider(volume: 0.64)
    let suite = "LocalAutomationManualChangeTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defaults.set(AutomationPermission.authorized.rawValue, forKey: "automationPermission")
    defer { defaults.removePersistentDomain(forName: suite) }
    let store = PlaybackStore(
        provider: provider,
        defaults: defaults,
        history: isolatedAutomationHistoryStore()
    )
    let controller = LocalAutomationController(store: store, defaults: defaults, runsScheduler: false)
    controller.setAction(.setSpotifyVolume)
    controller.setTargetVolumePercent(20)

    #expect(await controller.setShortcutActive(true) == .success)
    await provider.simulateUserVolume(0.8)
    #expect(await controller.setShortcutActive(false) == .success)
    #expect(await provider.recordedCommands() == [.volume(0.2)])
}

@MainActor
private func isolatedAutomationHistoryStore() -> PlaybackHistoryStore {
    let fileURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("MenuMusicAutomationTests-\(UUID().uuidString).json")
    return PlaybackHistoryStore(fileURL: fileURL)
}
