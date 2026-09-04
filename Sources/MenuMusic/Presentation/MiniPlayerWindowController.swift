import AppKit
@preconcurrency import Combine
import SwiftUI

@MainActor
final class MiniPlayerWindowController: NSWindowController, NSWindowDelegate {
    private static let compactContentSize = NSSize(width: 344, height: 110)
    private static let expandedMinimumSize = NSSize(width: 360, height: 230)
    private static let expandedMaximumSize = NSSize(width: 520, height: 420)

    private let store: PlaybackStore
    private let presentation: MiniPlayerPresentationState
    private let showHistory: () -> Void
    private var shouldCenterOnFirstShow: Bool
    private var isLive = false
    private var keyMonitor: Any?
    private var cancellables = Set<AnyCancellable>()

    init(
        store: PlaybackStore,
        spotifyAccount: SpotifyAccountController,
        presentation: MiniPlayerPresentationState? = nil,
        frameAutosaveName: String = "MenuMusicMiniPlayerWindow",
        showHistory: @escaping () -> Void = {}
    ) {
        let presentation = presentation ?? MiniPlayerPresentationState()
        let hostingController = NSHostingController(
            rootView: MiniPlayerView(
                store: store,
                presentation: presentation,
                spotifyAccount: spotifyAccount,
                showHistory: showHistory
            )
        )
        hostingController.sizingOptions = []

        let initialSize = presentation.isExpanded
            ? Self.clampedExpandedSize(presentation.expandedSize)
            : Self.compactContentSize
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.string("MenuMusic Mini Player")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.contentViewController = hostingController
        let restoredFrame: Bool
        if frameAutosaveName.isEmpty {
            restoredFrame = false
        } else {
            restoredFrame = window.setFrameUsingName(frameAutosaveName)
            window.setFrameAutosaveName(frameAutosaveName)
        }
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true

        self.store = store
        self.presentation = presentation
        self.showHistory = showHistory
        shouldCenterOnFirstShow = !restoredFrame
        super.init(window: window)

        window.delegate = self
        applyExpandedState(presentation.isExpanded, animated: false, preserveRestoredSize: restoredFrame)
        applyPinnedState(presentation.isPinned)
        observePresentation()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func toggle() {
        guard let window else { return }
        if window.isVisible {
            window.orderOut(nil)
            updateLiveUpdates()
        } else {
            show()
        }
    }

    func show() {
        guard let window else { return }
        showWindow(nil)
        if shouldCenterOnFirstShow {
            window.center()
            shouldCenterOnFirstShow = false
        }
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
        updateLiveUpdates()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        updateLiveUpdates()
    }

    /// The mini player is the only window that shows a moving position, so the
    /// store polls every second only while this window is actually on screen.
    private func updateLiveUpdates() {
        let shouldBeLive = window?.occlusionState.contains(.visible) == true
        guard shouldBeLive != isLive else { return }
        isLive = shouldBeLive
        if shouldBeLive {
            store.beginLiveUpdates()
        } else {
            store.endLiveUpdates()
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        installKeyMonitor()
    }

    func windowDidResignKey(_ notification: Notification) {
        removeKeyMonitor()
    }

    func windowDidEndLiveResize(_ notification: Notification) {
        guard presentation.isExpanded, let window else { return }
        presentation.saveExpandedSize(window.contentLayoutRect.size)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if presentation.isExpanded {
            presentation.saveExpandedSize(sender.contentLayoutRect.size)
        }
        sender.orderOut(nil)
        updateLiveUpdates()
        return false
    }

    private func observePresentation() {
        presentation.$isExpanded
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] expanded in
                self?.applyExpandedState(expanded, animated: true, preserveRestoredSize: false)
            }
            .store(in: &cancellables)

        presentation.$isPinned
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] pinned in self?.applyPinnedState(pinned) }
            .store(in: &cancellables)
    }

    private func applyExpandedState(
        _ expanded: Bool,
        animated: Bool,
        preserveRestoredSize: Bool
    ) {
        guard let window else { return }

        if expanded {
            window.contentMinSize = Self.expandedMinimumSize
            window.contentMaxSize = Self.expandedMaximumSize
        } else {
            if !preserveRestoredSize, window.contentLayoutRect.size != Self.compactContentSize {
                presentation.saveExpandedSize(window.contentLayoutRect.size)
            }
            window.contentMinSize = Self.compactContentSize
            window.contentMaxSize = Self.compactContentSize
        }

        let targetSize: NSSize
        if preserveRestoredSize {
            targetSize = expanded
                ? Self.clampedExpandedSize(window.contentLayoutRect.size)
                : Self.compactContentSize
        } else {
            targetSize = expanded
                ? Self.clampedExpandedSize(presentation.expandedSize)
                : Self.compactContentSize
        }
        resizeWindow(to: targetSize, animated: animated)
    }

    private func applyPinnedState(_ pinned: Bool) {
        guard let window else { return }
        window.level = pinned ? .floating : .normal
        window.collectionBehavior = pinned ? [.canJoinAllSpaces, .fullScreenAuxiliary] : []
    }

    private func resizeWindow(to contentSize: NSSize, animated: Bool) {
        guard let window else { return }
        let currentFrame = window.frame
        let targetFrameSize = window.frameRect(
            forContentRect: NSRect(origin: .zero, size: contentSize)
        ).size
        let targetFrame = NSRect(
            x: currentFrame.minX,
            y: currentFrame.maxY - targetFrameSize.height,
            width: targetFrameSize.width,
            height: targetFrameSize.height
        )
        let shouldAnimate = animated
            && window.isVisible
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        window.setFrame(targetFrame, display: true, animate: shouldAnimate)
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window, !event.isARepeat else { return event }
            return self.handleKeyEvent(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        guard let keyMonitor else { return }
        NSEvent.removeMonitor(keyMonitor)
        self.keyMonitor = nil
    }

    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "c" {
            store.copyCurrentTrack(.titleAndArtist)
            return true
        }
        guard modifiers.isEmpty else { return false }

        switch event.keyCode {
        case 49:
            Task { await store.playPause() }
        case 123:
            Task { await store.previous() }
        case 124:
            Task { await store.next() }
        case 14:
            presentation.isExpanded.toggle()
        case 35:
            presentation.isPinned.toggle()
        case 4:
            showHistory()
        case 53:
            window?.orderOut(nil)
        default:
            return false
        }
        return true
    }

    private static func clampedExpandedSize(_ size: CGSize) -> NSSize {
        NSSize(
            width: min(max(size.width, expandedMinimumSize.width), expandedMaximumSize.width),
            height: min(max(size.height, expandedMinimumSize.height), expandedMaximumSize.height)
        )
    }
}
