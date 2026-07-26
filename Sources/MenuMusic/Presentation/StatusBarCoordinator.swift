import AppKit
@preconcurrency import Combine
import SwiftUI

@MainActor
final class StatusBarCoordinator: NSObject {
    private let store: PlaybackStore
    private let diagnostics: AppDiagnosticsController
    private let spotifyAccount: SpotifyAccountController
    private let statusItem: NSStatusItem
    private let popover = NSPopover()
    private let miniPlayerController: MiniPlayerWindowController
    private let historyController: PlaybackHistoryWindowController
    private let settingsController: SettingsWindowController
    private let volumeHUDController = SpotifyVolumeHUDController()
    private let mouseCaptureView = StatusBarMouseCaptureView(frame: .zero)
    private var pendingSpotifyVolume: Double?
    private var spotifyVolumeCommitTask: Task<Void, Never>?
    private var lastSpotifyVolumeCommitTimestamp = -Double.greatestFiniteMagnitude
    private var cancellables = Set<AnyCancellable>()

    init(
        store: PlaybackStore,
        diagnostics: AppDiagnosticsController,
        localAutomation: LocalAutomationController,
        spotifyAccount: SpotifyAccountController
    ) {
        self.store = store
        self.diagnostics = diagnostics
        self.spotifyAccount = spotifyAccount
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "MenuMusicStatusItemV2"
        let historyController = PlaybackHistoryWindowController(store: store)
        self.historyController = historyController
        miniPlayerController = MiniPlayerWindowController(
            store: store,
            spotifyAccount: spotifyAccount,
            showHistory: { [weak historyController] in historyController?.show() }
        )
        settingsController = SettingsWindowController(
            store: store,
            diagnostics: diagnostics,
            localAutomation: localAutomation,
            spotifyAccount: spotifyAccount
        )
        super.init()

        diagnostics.configureMenuBarVisibilityProvider { [weak statusItem] in
            statusItem?.isVisible == true && statusItem?.button != nil
        }
        configureStatusItem()
        configurePopover()
        observePlayback()
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        statusItem.isVisible = true
        button.imagePosition = .imageLeading
        button.imageScaling = .scaleProportionallyDown
        button.target = self
        button.action = #selector(togglePopoverFromStatusItem(_:))
        mouseCaptureView.frame = button.bounds
        mouseCaptureView.autoresizingMask = [.width, .height]
        mouseCaptureView.onMouseButton = { [weak self, weak button] buttonNumber in
            guard let self, let button else { return }
            self.handle(StatusBarInteraction.resolve(buttonNumber: buttonNumber), from: button)
        }
        mouseCaptureView.onScroll = { [weak self] delta in
            self?.scheduleSpotifyVolumeAdjustment(by: delta)
        }
        mouseCaptureView.onNavigation = { [weak self, weak button] interaction in
            guard let self, let button else { return }
            self.handle(interaction, from: button)
        }
        mouseCaptureView.onPlaybackToggle = { [weak self, weak button] in
            guard let self, let button else { return }
            self.handle(.playPause, from: button)
        }
        button.addSubview(mouseCaptureView)
        updateStatusItem(phase: store.phase, snapshot: store.snapshot)
    }

    private func configurePopover() {
        popover.behavior = .transient
        popover.animates = !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let hostingController = NSHostingController(
            rootView: PlaybackPopoverView(
                store: store,
                spotifyAccount: spotifyAccount,
                showMiniPlayer: { [weak miniPlayerController] in miniPlayerController?.toggle() },
                showHistory: { [weak historyController] in historyController?.show() },
                showSettings: { [weak settingsController] in settingsController?.show() }
            )
        )
        hostingController.sizingOptions = [.preferredContentSize]
        popover.contentViewController = hostingController
    }

    private func observePlayback() {
        Publishers.CombineLatest(store.$phase, store.$snapshot)
            .sink { [weak self] phase, snapshot in
                self?.updateStatusItem(phase: phase, snapshot: snapshot)
            }
            .store(in: &cancellables)
    }

    private func updateStatusItem(phase: PlaybackPhase, snapshot: PlaybackSnapshot) {
        guard let button = statusItem.button else { return }
        let isPlaying = phase == .playing
        let accessibilityDescription = L10n.string(isPlaying ? "Spotify is playing" : "Spotify playback")
        button.image = NSImage(
            systemSymbolName: isPlaying ? "waveform.circle.fill" : "waveform.circle",
            accessibilityDescription: accessibilityDescription
        ) ?? NSImage(systemSymbolName: "music.note", accessibilityDescription: accessibilityDescription)
        button.image?.isTemplate = true
        button.title = switch phase {
        case .playing, .paused:
            snapshot.track.map { track in
                let prefix = String(track.title.prefix(14))
                return " \(prefix)\(track.title.count > 14 ? "…" : "")"
            } ?? ""
        default:
            ""
        }
        button.toolTip = statusItemTooltip(phase: phase, snapshot: snapshot)
        mouseCaptureView.toolTip = button.toolTip
    }

    private func statusItemTooltip(phase: PlaybackPhase, snapshot: PlaybackSnapshot) -> String {
        switch phase {
        case .playing, .paused:
            guard let track = snapshot.track else { return "MenuMusic" }
            return "\(track.title) — \(track.artist)\n\(L10n.string("Scroll: Spotify volume · Pinch: play/pause · Swipe: previous/next"))"
        case .permissionRequired:
            return L10n.string("MenuMusic needs Spotify Automation access")
        case .unavailable:
            return L10n.string("Spotify is not running")
        case .idle:
            return L10n.string("Nothing playing")
        case .transientError:
            return L10n.string("Spotify is not responding")
        }
    }

    private func handle(_ interaction: StatusBarInteraction, from button: NSStatusBarButton) {
        switch interaction {
        case .togglePopover:
            togglePopover(from: button)
        case .showContextMenu:
            showContextMenu(from: button)
        case .playPause:
            performPlaybackCommand(from: button) { await self.store.playPause() }
        case .previous:
            performPlaybackCommand(from: button) { await self.store.previous() }
        case .next:
            performPlaybackCommand(from: button) { await self.store.next() }
        case .ignored:
            break
        }
    }

    private func performPlaybackCommand(
        from button: NSStatusBarButton,
        _ command: @escaping @MainActor () async -> Void
    ) {
        guard store.isPlayerAvailable else {
            showPopover(from: button)
            return
        }
        Task { await command() }
    }

    private func scheduleSpotifyVolumeAdjustment(by delta: Double) {
        guard delta != 0,
              store.isPlayerAvailable,
              store.snapshot.capabilities.canSetPlayerVolume else { return }

        let currentVolume = pendingSpotifyVolume ?? store.snapshot.playerVolume
        let targetVolume = min(max(currentVolume + delta, 0), 1)
        guard targetVolume != currentVolume else { return }
        pendingSpotifyVolume = targetVolume
        if !popover.isShown, let button = statusItem.button {
            let displayVolume = StatusBarScroll.optimisticDisplayVolume(
                target: targetVolume,
                delta: delta
            )
            volumeHUDController.show(volume: displayVolume, relativeTo: button)
        }
        guard spotifyVolumeCommitTask == nil else { return }
        spotifyVolumeCommitTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled, self.pendingSpotifyVolume != nil {
                let elapsed = ProcessInfo.processInfo.systemUptime - self.lastSpotifyVolumeCommitTimestamp
                let remainingDelay = 0.05 - elapsed
                if remainingDelay > 0 {
                    do {
                        try await Task.sleep(for: .seconds(remainingDelay))
                    } catch {
                        break
                    }
                }
                guard !Task.isCancelled, let latestTarget = self.pendingSpotifyVolume else { break }
                self.pendingSpotifyVolume = nil
                self.lastSpotifyVolumeCommitTimestamp = ProcessInfo.processInfo.systemUptime
                await self.store.setSpotifyVolume(latestTarget)
            }
            self.spotifyVolumeCommitTask = nil
        }
    }

    private func togglePopover(from button: NSStatusBarButton) {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover(from: button)
        }
    }

    @objc private func togglePopoverFromStatusItem(_ button: NSStatusBarButton) {
        togglePopover(from: button)
    }

    private func showPopover(from button: NSStatusBarButton) {
        volumeHUDController.close()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func showContextMenu(from button: NSStatusBarButton) {
        volumeHUDController.close()
        let menu = NSMenu()
        menu.addItem(withTitle: L10n.string("Open Spotify"), action: #selector(openSpotify), keyEquivalent: "")
        menu.addItem(withTitle: L10n.string("Playback History"), action: #selector(showHistory), keyEquivalent: "h")
        menu.addItem(withTitle: L10n.string("Show Mini Player"), action: #selector(showMiniPlayer), keyEquivalent: "")
        menu.addItem(withTitle: L10n.string("Settings"), action: #selector(showSettings), keyEquivalent: ",")
        menu.addItem(.separator())
        menu.addItem(withTitle: L10n.string("Quit MenuMusic"), action: #selector(quit), keyEquivalent: "q")
        for item in menu.items where item.action != nil { item.target = self }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.minY), in: button)
    }

    @objc private func openSpotify() { store.openSpotify() }
    @objc private func showHistory() { historyController.show() }
    @objc private func showMiniPlayer() { miniPlayerController.toggle() }
    @objc private func showSettings() { settingsController.show() }
    @objc private func quit() { NSApplication.shared.terminate(nil) }

    func presentPlayer() {
        guard let button = statusItem.button else { return }
        showPopover(from: button)
    }

    func presentMiniPlayer() {
        miniPlayerController.show()
    }

    func presentSettings() {
        settingsController.show()
    }
}

@MainActor
private final class StatusBarMouseCaptureView: NSView {
    var onMouseButton: ((Int) -> Void)?
    var onScroll: ((Double) -> Void)?
    var onNavigation: ((StatusBarInteraction) -> Void)?
    var onPlaybackToggle: (() -> Void)?
    private var scrollAccumulator = StatusBarScrollAccumulator()
    private var pinchAccumulator = StatusBarPinchAccumulator()
    private var lastScrollTimestamp = -Double.greatestFiniteMagnitude
    private var lastNavigationTimestamp = -Double.greatestFiniteMagnitude

    override func hitTest(_ point: NSPoint) -> NSView? {
        if NSApplication.shared.currentEvent?.modifierFlags.contains(.command) == true {
            return superview
        }
        return self
    }

    override func mouseDown(with event: NSEvent) {
        onMouseButton?(event.buttonNumber)
    }

    override func rightMouseDown(with event: NSEvent) {
        onMouseButton?(event.buttonNumber)
    }

    override func otherMouseDown(with event: NSEvent) {
        onMouseButton?(event.buttonNumber)
    }

    override func scrollWheel(with event: NSEvent) {
        if event.phase.contains(.began) || event.timestamp - lastScrollTimestamp >= 0.25 {
            scrollAccumulator.resetGesture()
        }
        lastScrollTimestamp = event.timestamp
        defer {
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                scrollAccumulator.resetGesture()
            }
        }

        guard event.momentumPhase.isEmpty else { return }
        let verticalDelta = Double(event.scrollingDeltaY)
        let rawHorizontalDelta = Double(event.scrollingDeltaX)
        let physicalHorizontalDelta = event.isDirectionInvertedFromDevice
            ? -rawHorizontalDelta
            : rawHorizontalDelta

        if event.hasPreciseScrollingDeltas, abs(physicalHorizontalDelta) > abs(verticalDelta) {
            if let interaction = scrollAccumulator.navigationInteraction(horizontalDelta: physicalHorizontalDelta) {
                dispatchNavigation(interaction, timestamp: event.timestamp)
            }
            return
        }

        // Smooth-scrolling utilities can label a physical wheel as precise and
        // send a large point delta for one detent. Native trackpad scrolling has
        // an active phase, which lets us preserve its proportional adjustment
        // while keeping a mouse detent at exactly one percent.
        let isTrackpadGesture = event.hasPreciseScrollingDeltas && !event.phase.isEmpty
        let cgEvent = event.cgEvent
        let lineDelta = cgEvent?.getIntegerValueField(.scrollWheelEventDeltaAxis1) ?? 0
        let isContinuous = cgEvent?.getIntegerValueField(.scrollWheelEventIsContinuous) ?? 0
        let isSyntheticWheelBurst = event.hasPreciseScrollingDeltas
            && event.phase.isEmpty
            && lineDelta == 0
            && isContinuous != 0
        let volumeDelta = if isSyntheticWheelBurst {
            scrollAccumulator.syntheticWheelVolumeDelta(verticalDelta: verticalDelta)
        } else {
            scrollAccumulator.spotifyVolumeDelta(
                verticalDelta: verticalDelta,
                isPrecise: isTrackpadGesture
            )
        }
        if volumeDelta != 0 {
            onScroll?(volumeDelta)
        }
    }

    override func swipe(with event: NSEvent) {
        guard let interaction = StatusBarScroll.navigationInteraction(forSwipeDeltaX: Double(event.deltaX)) else {
            super.swipe(with: event)
            return
        }
        dispatchNavigation(interaction, timestamp: event.timestamp)
    }

    override func magnify(with event: NSEvent) {
        if event.phase.contains(.began) {
            pinchAccumulator.resetGesture()
        }
        defer {
            if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
                pinchAccumulator.resetGesture()
            }
        }

        if pinchAccumulator.interaction(magnification: Double(event.magnification)) == .playPause {
            onPlaybackToggle?()
        }
    }

    private func dispatchNavigation(_ interaction: StatusBarInteraction, timestamp: TimeInterval) {
        guard timestamp - lastNavigationTimestamp >= 0.2 else { return }
        lastNavigationTimestamp = timestamp
        onNavigation?(interaction)
    }
}
