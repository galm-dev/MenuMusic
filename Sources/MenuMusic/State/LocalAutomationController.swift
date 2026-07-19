import Combine
import Foundation

@MainActor
final class LocalAutomationController: ObservableObject {
    @Published private(set) var configuration: LocalAutomationConfiguration
    @Published private(set) var scheduleActive = false
    @Published private(set) var shortcutActive: Bool
    @Published private(set) var isApplying = false
    @Published private(set) var lastEvent: String?
    @Published private(set) var errorMessage: String?

    private let store: PlaybackStore
    private let defaults: UserDefaults
    private let calendar: Calendar
    private let now: () -> Date
    private let runsScheduler: Bool
    private var restorePoint: LocalAutomationRestorePoint?
    private var schedulerTask: Task<Void, Never>?

    init(
        store: PlaybackStore,
        defaults: UserDefaults = .standard,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init,
        runsScheduler: Bool = true
    ) {
        self.store = store
        self.defaults = defaults
        self.calendar = calendar
        self.now = now
        self.runsScheduler = runsScheduler

        if let data = defaults.data(forKey: Keys.configuration),
           let decoded = try? JSONDecoder().decode(LocalAutomationConfiguration.self, from: data) {
            configuration = decoded
        } else {
            configuration = LocalAutomationConfiguration()
        }
        shortcutActive = defaults.bool(forKey: Keys.shortcutActive)
        if let data = defaults.data(forKey: Keys.restorePoint) {
            restorePoint = try? JSONDecoder().decode(LocalAutomationRestorePoint.self, from: data)
        }
    }

    deinit {
        schedulerTask?.cancel()
    }

    var isActive: Bool { restorePoint != nil && (scheduleActive || shortcutActive) }
    var hasPendingRestore: Bool { restorePoint != nil && !scheduleActive && !shortcutActive }

    var statusLabel: String {
        if isApplying { return L10n.string("Updating") }
        if errorMessage != nil { return L10n.string("Needs attention") }
        if hasPendingRestore { return L10n.string("Restore pending") }
        if isActive { return L10n.string("Active") }
        return configuration.scheduleEnabled ? L10n.string("Scheduled") : L10n.string("Off")
    }

    var reportValue: String {
        let schedule = configuration.scheduleEnabled
            ? "\(timeLabel(for: configuration.startMinute))–\(timeLabel(for: configuration.endMinute))"
            : L10n.string("Off")
        return "\(statusLabel); \(L10n.string("Schedule")): \(schedule); \(L10n.string("Action")): \(configuration.action.label)"
    }

    func start() {
        guard schedulerTask == nil else { return }
        schedulerTask = Task { [weak self] in
            guard let self else { return }
            await self.evaluateSchedule()
            guard self.runsScheduler else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(15))
                guard !Task.isCancelled else { return }
                await self.evaluateSchedule()
            }
        }
    }

    func setScheduleEnabled(_ enabled: Bool) {
        configuration.scheduleEnabled = enabled
        persistConfiguration()
        Task { await evaluateSchedule() }
    }

    func setStartDate(_ date: Date) {
        configuration.startMinute = minuteOfDay(for: date)
        persistConfiguration()
        Task { await evaluateSchedule() }
    }

    func setEndDate(_ date: Date) {
        configuration.endMinute = minuteOfDay(for: date)
        persistConfiguration()
        Task { await evaluateSchedule() }
    }

    func setAction(_ action: LocalAutomationAction) {
        guard !isActive else { return }
        configuration.action = action
        persistConfiguration()
    }

    func setTargetVolumePercent(_ percent: Int) {
        guard !isActive else { return }
        configuration.targetVolumePercent = min(max(percent, 0), 100)
        persistConfiguration()
    }

    func date(for minute: Int) -> Date {
        calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: now()) ?? now()
    }

    func evaluateSchedule(at date: Date? = nil) async {
        let shouldBeActive = configuration.contains(minuteOfDay: minuteOfDay(for: date ?? now()))
        if scheduleActive != shouldBeActive {
            scheduleActive = shouldBeActive
            await reconcile()
        } else if hasPendingRestore {
            await reconcile()
        }
    }

    func setShortcutActive(_ enabled: Bool) async -> IntentCommandOutcome {
        shortcutActive = enabled
        defaults.set(enabled, forKey: Keys.shortcutActive)
        await reconcile()
        if enabled {
            return isActive ? .success : readinessOutcome()
        }
        return hasPendingRestore ? readinessOutcome() : .success
    }

    private func reconcile() async {
        guard !isApplying else { return }
        isApplying = true
        defer { isApplying = false }

        while true {
            let shouldBeActive = scheduleActive || shortcutActive
            let previousRestorePoint = restorePoint
            if shouldBeActive, restorePoint == nil {
                await activate()
            } else if !shouldBeActive, restorePoint != nil {
                await restore()
            } else {
                return
            }

            let matchesLatestRequest = (restorePoint != nil) == (scheduleActive || shortcutActive)
            if matchesLatestRequest || restorePoint == previousRestorePoint {
                return
            }
        }
    }

    private func activate() async {
        await store.refresh()
        guard readinessOutcome() == .success else {
            errorMessage = readinessMessage()
            lastEvent = L10n.string("Could not start automation")
            return
        }

        let targetVolume = Double(configuration.targetVolumePercent) / 100
        let point = LocalAutomationRestorePoint(
            action: configuration.action,
            wasPlaying: store.phase == .playing,
            previousVolume: store.snapshot.playerVolume,
            appliedVolume: configuration.action == .setSpotifyVolume ? targetVolume : nil
        )
        restorePoint = point
        persistRestorePoint()

        switch configuration.action {
        case .pauseSpotify:
            if point.wasPlaying { await store.playPause() }
        case .setSpotifyVolume:
            await store.setSpotifyVolume(targetVolume)
        }

        guard store.errorMessage == nil else {
            errorMessage = store.errorMessage
            lastEvent = L10n.string("Could not start automation")
            return
        }

        errorMessage = nil
        lastEvent = L10n.string("Automation started")
    }

    private func restore() async {
        guard let point = restorePoint else { return }
        await store.refresh()
        guard readinessOutcome() == .success else {
            errorMessage = readinessMessage()
            lastEvent = L10n.string("Restore pending")
            return
        }

        switch point.action {
        case .pauseSpotify:
            if point.wasPlaying, store.phase == .paused {
                await store.playPause()
            }
        case .setSpotifyVolume:
            if let appliedVolume = point.appliedVolume,
               abs(store.snapshot.playerVolume - appliedVolume) <= 0.015 {
                await store.setSpotifyVolume(point.previousVolume)
            }
        }

        guard store.errorMessage == nil else {
            errorMessage = store.errorMessage
            lastEvent = L10n.string("Restore pending")
            return
        }
        restorePoint = nil
        persistRestorePoint()
        errorMessage = nil
        lastEvent = L10n.string("Previous Spotify state restored")
    }

    private func readinessOutcome() -> IntentCommandOutcome {
        switch store.availability {
        case .notInstalled: return .spotifyNotInstalled
        case .notRunning: return .spotifyNotRunning
        case .unknown: return .failed
        case .running: break
        }
        guard store.permission == .authorized else { return .automationRequired }
        return store.phase == .transientError ? .failed : .success
    }

    private func readinessMessage() -> String {
        switch readinessOutcome() {
        case .spotifyNotInstalled: L10n.string("Spotify is not installed.")
        case .spotifyNotRunning: L10n.string("Spotify is not running.")
        case .automationRequired: L10n.string("Automation access is required to control Spotify.")
        default: L10n.string("The command could not be completed.")
        }
    }

    private func minuteOfDay(for date: Date) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    private func timeLabel(for minute: Int) -> String {
        DateFormatter.localizedString(from: date(for: minute), dateStyle: .none, timeStyle: .short)
    }

    private func persistConfiguration() {
        if let data = try? JSONEncoder().encode(configuration) {
            defaults.set(data, forKey: Keys.configuration)
        }
    }

    private func persistRestorePoint() {
        if let restorePoint, let data = try? JSONEncoder().encode(restorePoint) {
            defaults.set(data, forKey: Keys.restorePoint)
        } else {
            defaults.removeObject(forKey: Keys.restorePoint)
        }
    }

    private enum Keys {
        static let configuration = "localAutomation.configuration"
        static let shortcutActive = "localAutomation.shortcutActive"
        static let restorePoint = "localAutomation.restorePoint"
    }
}
