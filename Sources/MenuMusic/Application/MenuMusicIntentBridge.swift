import Foundation

enum IntentCommandOutcome: Sendable, Equatable {
    case success
    case spotifyNotInstalled
    case spotifyNotRunning
    case automationRequired
    case noTrack
    case failed
}

@MainActor
final class MenuMusicIntentBridge {
    static let shared = MenuMusicIntentBridge()

    private weak var store: PlaybackStore?
    private weak var localAutomation: LocalAutomationController?
    private var presentPlayerAction: (() -> Void)?
    private var presentMiniPlayerAction: (() -> Void)?

    init() {}

    func configure(store: PlaybackStore, localAutomation: LocalAutomationController? = nil) {
        self.store = store
        self.localAutomation = localAutomation
    }

    func configurePresentation(
        presentPlayer: @escaping () -> Void,
        presentMiniPlayer: @escaping () -> Void
    ) {
        presentPlayerAction = presentPlayer
        presentMiniPlayerAction = presentMiniPlayer
    }

    func playPause() async -> IntentCommandOutcome {
        await performPlaybackCommand { store in
            await store.playPause()
        }
    }

    func next() async -> IntentCommandOutcome {
        await performPlaybackCommand { store in
            await store.next()
        }
    }

    func previous() async -> IntentCommandOutcome {
        await performPlaybackCommand { store in
            await store.previous()
        }
    }

    func setSpotifyVolume(percent: Int) async -> IntentCommandOutcome {
        guard let store else { return .failed }
        let readiness = await prepare(store)
        guard readiness == .success else { return readiness }
        let value = Double(min(max(percent, 0), 100)) / 100
        await store.setSpotifyVolume(value)
        return store.errorMessage == nil ? .success : .failed
    }

    func copyCurrentTrack() async -> IntentCommandOutcome {
        guard let store else { return .failed }
        let readiness = await prepare(store)
        guard readiness == .success else { return readiness }
        guard store.snapshot.track != nil else { return .noTrack }
        store.copyCurrentTrack(.titleAndArtist)
        return .success
    }

    func startQuietMode() async -> IntentCommandOutcome {
        guard let localAutomation else { return .failed }
        return await localAutomation.setShortcutActive(true)
    }

    func endQuietMode() async -> IntentCommandOutcome {
        guard let localAutomation else { return .failed }
        return await localAutomation.setShortcutActive(false)
    }

    func presentPlayer() async -> IntentCommandOutcome {
        guard let action = await waitForPresentationAction({ self.presentPlayerAction }) else {
            return .failed
        }
        action()
        return .success
    }

    func presentMiniPlayer() async -> IntentCommandOutcome {
        guard let action = await waitForPresentationAction({ self.presentMiniPlayerAction }) else {
            return .failed
        }
        action()
        return .success
    }

    private func performPlaybackCommand(
        _ command: @escaping @MainActor (PlaybackStore) async -> Void
    ) async -> IntentCommandOutcome {
        guard let store else { return .failed }
        let readiness = await prepare(store)
        guard readiness == .success else { return readiness }
        await command(store)
        return store.errorMessage == nil ? .success : .failed
    }

    private func prepare(_ store: PlaybackStore) async -> IntentCommandOutcome {
        await store.refresh()
        switch store.availability {
        case .unknown:
            return .failed
        case .notInstalled:
            return .spotifyNotInstalled
        case .notRunning:
            return .spotifyNotRunning
        case .running:
            break
        }
        guard store.permission == .authorized else { return .automationRequired }
        return store.phase == .transientError ? .failed : .success
    }

    private func waitForPresentationAction(
        _ action: @escaping @MainActor () -> (() -> Void)?
    ) async -> (() -> Void)? {
        for _ in 0..<20 {
            if let availableAction = action() { return availableAction }
            try? await Task.sleep(for: .milliseconds(50))
        }
        return nil
    }
}
