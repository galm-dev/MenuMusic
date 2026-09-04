@preconcurrency import AppKit
import Combine
import Foundation

@MainActor
final class PlaybackStore: ObservableObject {
    @Published private(set) var phase: PlaybackPhase = .unavailable
    @Published private(set) var availability: PlayerAvailability = .unknown
    @Published private(set) var snapshot: PlaybackSnapshot = .idle
    @Published private(set) var systemAudio: SystemAudioSnapshot = .unavailable
    @Published private(set) var permission: AutomationPermission
    @Published private(set) var errorMessage: String?
    @Published private(set) var trackActionFeedback: String?
    @Published var preferredVolumeTarget: PreferredVolumeTarget {
        didSet { defaults.set(preferredVolumeTarget.rawValue, forKey: Keys.preferredVolumeTarget) }
    }

    let history: PlaybackHistoryStore

    private let provider: any PlaybackProvider
    private let audioService: SystemAudioService
    private let defaults: UserDefaults
    private var pollingTask: Task<Void, Never>?
    private var commandInFlight = false
    private var playbackRevision = 0
    private var feedbackTask: Task<Void, Never>?
    private var liveObservers = 0
    private var externalObservers: [any NSObjectProtocol] = []

    init(
        provider: any PlaybackProvider = SpotifyPlaybackProvider(),
        audioService: SystemAudioService = SystemAudioService(),
        defaults: UserDefaults = .standard,
        history: PlaybackHistoryStore? = nil
    ) {
        self.provider = provider
        self.audioService = audioService
        self.defaults = defaults
        self.history = history ?? PlaybackHistoryStore()
        permission = AutomationPermission(rawValue: defaults.string(forKey: Keys.automationPermission) ?? "") ?? .notRequested
        preferredVolumeTarget = PreferredVolumeTarget(rawValue: defaults.string(forKey: Keys.preferredVolumeTarget) ?? "") ?? .spotify
    }

    deinit {
        pollingTask?.cancel()
        feedbackTask?.cancel()
        for observer in externalObservers {
            DistributedNotificationCenter.default().removeObserver(observer)
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    var menuBarTitle: String {
        guard phase == .playing || phase == .paused else { return "" }
        return snapshot.track?.title ?? ""
    }

    var isPlayerAvailable: Bool { phase == .playing || phase == .paused || phase == .idle }

    func start() {
        guard pollingTask == nil else { return }
        observeExternalEvents()
        restartPolling()
    }

    /// Registers a view that shows the playback position, which is the only
    /// reason to ask Spotify for a snapshot every second. Every call must be
    /// balanced with `endLiveUpdates()`.
    func beginLiveUpdates() {
        liveObservers += 1
        guard liveObservers == 1, pollingTask != nil else { return }
        restartPolling()
    }

    func endLiveUpdates() {
        guard liveObservers > 0 else { return }
        liveObservers -= 1
        guard liveObservers == 0, pollingTask != nil else { return }
        restartPolling()
    }

    private var pollInterval: TimeInterval {
        // With no position on screen the menu bar only needs the track and the
        // play state, and Spotify posts those as they happen; this poll is the
        // fallback for changes that arrive without a notification.
        guard liveObservers > 0 else { return phase == .unavailable ? 60 : 30 }
        return switch phase {
        case .playing: 1
        case .paused, .idle: 3
        default: 10
        }
    }

    private func restartPolling(initialDelay: TimeInterval = 0) {
        pollingTask?.cancel()
        pollingTask = Task { [weak self] in
            if initialDelay > 0 {
                do { try await Task.sleep(for: .seconds(initialDelay)) } catch { return }
            }
            while !Task.isCancelled {
                guard let self else { return }
                await self.refresh()
                let seconds = self.pollInterval
                do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            }
        }
    }

    /// Coalesces bursts of Spotify notifications into a single refresh, and
    /// restarts the poll so the next interval matches the new state.
    private func scheduleImmediateRefresh() {
        restartPolling(initialDelay: 0.15)
    }

    private func observeExternalEvents() {
        guard externalObservers.isEmpty else { return }
        externalObservers.append(
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name("com.spotify.client.PlaybackStateChanged"),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in self?.scheduleImmediateRefresh() }
            }
        )

        for name in [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification
        ] {
            externalObservers.append(
                NSWorkspace.shared.notificationCenter.addObserver(
                    forName: name,
                    object: nil,
                    queue: .main
                ) { [weak self] notification in
                    let application = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                        as? NSRunningApplication
                    guard application?.bundleIdentifier == "com.spotify.client" else { return }
                    Task { @MainActor in self?.scheduleImmediateRefresh() }
                }
            )
        }
    }

    func refresh() async {
        // The Mac output volume is only shown next to the position, so it is
        // read on the same cadence as the position.
        if liveObservers > 0 {
            setSystemAudio(await audioService.snapshot())
        }
        guard !commandInFlight else { return }
        let availability = await provider.availability()
        setAvailability(availability)
        guard !commandInFlight else { return }
        guard availability == .running else {
            setPhase(.unavailable)
            setSnapshot(.idle)
            history.observe(.idle)
            setErrorMessage(availability == .notInstalled ? L10n.string("Spotify is not installed.") : nil)
            return
        }
        guard permission != .notRequested else {
            setPhase(.permissionRequired)
            return
        }
        await loadSnapshot()
    }

    func requestAccess() async {
        await loadSnapshot()
    }

    func playPause() async {
        guard !commandInFlight else { return }
        let previousPhase = phase
        setPhase(phase == .playing ? .paused : .playing)
        if !(await performCommand({ try await self.provider.playPause() })) {
            setPhase(previousPhase)
        }
    }

    func next() async {
        await performCommand({ try await self.provider.next() })
    }

    func previous() async {
        await performCommand({ try await self.provider.previous() })
    }

    func seek(to seconds: TimeInterval) async {
        guard !commandInFlight else { return }
        let oldPosition = snapshot.position
        let originalTrack = snapshot.track
        snapshot.position = seconds
        commandInFlight = true
        playbackRevision &+= 1
        let commandRevision = playbackRevision
        defer { commandInFlight = false }

        do {
            try await provider.seek(to: seconds)
            setErrorMessage(nil)
            if let confirmed = await confirmedSnapshot(
                afterSeekingTo: seconds,
                originalTrack: originalTrack,
                revision: commandRevision
            ) {
                apply(confirmed)
            }
        } catch {
            setErrorMessage(error.localizedDescription)
            snapshot.position = oldPosition
        }
    }

    func setSpotifyVolume(_ value: Double) async {
        guard !commandInFlight else { return }
        let oldVolume = snapshot.playerVolume
        snapshot.playerVolume = value
        commandInFlight = true
        playbackRevision &+= 1
        defer { commandInFlight = false }

        do {
            try await provider.setVolume(value)
            setErrorMessage(nil)
        } catch {
            snapshot.playerVolume = oldVolume
            setErrorMessage(error.localizedDescription)
        }
    }

    func setSystemVolume(_ value: Double) async {
        systemAudio.volume = value
        do {
            try await audioService.setVolume(value)
            setErrorMessage(nil)
        } catch {
            setErrorMessage(error.localizedDescription)
            setSystemAudio(await audioService.snapshot())
        }
    }

    func toggleSystemMute() async {
        do {
            try await audioService.setMuted(!systemAudio.isMuted)
            setSystemAudio(await audioService.snapshot())
        } catch { setErrorMessage(error.localizedDescription) }
    }

    func openSpotify() {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.spotify.client") {
            NSWorkspace.shared.openApplication(at: url, configuration: .init())
        }
    }

    func openCurrentTrack() {
        guard let track = snapshot.track else {
            showTrackActionFeedback(L10n.string("Spotify link unavailable"))
            return
        }
        openTrack(track)
    }

    func openTrack(_ track: Track) {
        guard let url = track.preferredSpotifyURL else {
            showTrackActionFeedback(L10n.string("Spotify link unavailable"))
            return
        }
        NSWorkspace.shared.open(url)
    }

    func copyCurrentTrack(_ field: TrackCopyField) {
        guard let track = snapshot.track else {
            showTrackActionFeedback(L10n.string(field == .link ? "Spotify link unavailable" : "Nothing to copy"))
            return
        }
        copyTrack(track, field: field)
    }

    func copyTrack(_ track: Track, field: TrackCopyField) {
        guard let value = field.value(for: track) else {
            showTrackActionFeedback(L10n.string(field == .link ? "Spotify link unavailable" : "Nothing to copy"))
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.setString(value, forType: .string) else {
            showTrackActionFeedback(L10n.string("Copy failed"))
            return
        }
        showTrackActionFeedback(field.confirmation)
    }

    func openAutomationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") else { return }
        NSWorkspace.shared.open(url)
    }

    private func loadSnapshot() async {
        let requestedRevision = playbackRevision
        do {
            let newSnapshot = try await provider.snapshot()
            guard requestedRevision == playbackRevision else { return }
            apply(newSnapshot)
        } catch PlaybackProviderError.permissionDenied {
            guard requestedRevision == playbackRevision else { return }
            setPermission(.denied)
            setPhase(.permissionRequired)
            setErrorMessage(L10n.string("Automation access is required to control Spotify."))
        } catch {
            guard requestedRevision == playbackRevision else { return }
            setPhase(.transientError)
            setErrorMessage(error.localizedDescription)
        }
    }

    private func confirmedSnapshot(
        afterSeekingTo target: TimeInterval,
        originalTrack: Track?,
        revision: Int
    ) async -> PlaybackSnapshot? {
        for _ in 0..<8 {
            do {
                try await Task.sleep(for: .milliseconds(125))
            } catch {
                return nil
            }
            guard let candidate = try? await provider.snapshot() else { continue }
            guard revision == playbackRevision else { return nil }
            if candidate.track != originalTrack || abs(candidate.position - target) <= 3 {
                return candidate
            }
        }
        return nil
    }

    private func apply(_ newSnapshot: PlaybackSnapshot) {
        setSnapshot(newSnapshot)
        setPhase(newSnapshot.phase)
        history.observe(newSnapshot)
        setPermission(.authorized)
        setErrorMessage(nil)
    }

    // Assigning a published property notifies every open window even when the
    // value is unchanged, which rebuilds the whole SwiftUI graph on each poll.
    private func setPhase(_ value: PlaybackPhase) {
        guard phase != value else { return }
        phase = value
    }

    private func setSnapshot(_ value: PlaybackSnapshot) {
        guard snapshot != value else { return }
        snapshot = value
    }

    private func setAvailability(_ value: PlayerAvailability) {
        guard availability != value else { return }
        availability = value
    }

    private func setSystemAudio(_ value: SystemAudioSnapshot) {
        guard systemAudio != value else { return }
        systemAudio = value
    }

    private func setErrorMessage(_ value: String?) {
        guard errorMessage != value else { return }
        errorMessage = value
    }

    @discardableResult
    private func performCommand(_ command: () async throws -> Void) async -> Bool {
        guard !commandInFlight else { return false }
        commandInFlight = true
        playbackRevision &+= 1
        defer { commandInFlight = false }
        do {
            try await command()
            setErrorMessage(nil)
            try? await Task.sleep(for: .milliseconds(250))
            await loadSnapshot()
            return true
        } catch {
            setErrorMessage(error.localizedDescription)
            return false
        }
    }

    private func setPermission(_ value: AutomationPermission) {
        guard permission != value else { return }
        permission = value
        defaults.set(value.rawValue, forKey: Keys.automationPermission)
    }

    private func showTrackActionFeedback(_ message: String) {
        feedbackTask?.cancel()
        feedbackTask = Task { [weak self] in
            await Task.yield()
            guard !Task.isCancelled else { return }
            self?.trackActionFeedback = message
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            self?.trackActionFeedback = nil
        }
    }

    private enum Keys {
        static let automationPermission = "automationPermission"
        static let preferredVolumeTarget = "preferredVolumeTarget"
    }
}
