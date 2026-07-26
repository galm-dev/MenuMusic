@preconcurrency import AppKit
import Combine
import Foundation

enum MenuBarVisibility: Sendable, Equatable {
    case unknown
    case visible
    case hidden

    var reportValue: String {
        switch self {
        case .unknown: L10n.string("Unknown")
        case .visible: L10n.string("Visible")
        case .hidden: L10n.string("Not visible")
        }
    }
}

@MainActor
final class AppDiagnosticsController: ObservableObject {
    @Published private(set) var menuBarVisibility: MenuBarVisibility = .unknown
    @Published private(set) var copyFeedback: String?

    let version: String
    let build: String
    let operatingSystem: String

    private var menuBarVisibilityProvider: (() -> Bool)?
    private var feedbackTask: Task<Void, Never>?

    init() {
        let bundle = Bundle.main
        version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Development"
        build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
        operatingSystem = ProcessInfo.processInfo.operatingSystemVersionString
    }

    init(version: String, build: String, operatingSystem: String) {
        self.version = version
        self.build = build
        self.operatingSystem = operatingSystem
    }

    deinit {
        feedbackTask?.cancel()
    }

    func configureMenuBarVisibilityProvider(_ provider: @escaping () -> Bool) {
        menuBarVisibilityProvider = provider
        refresh()
    }

    func refresh() {
        guard let menuBarVisibilityProvider else {
            menuBarVisibility = .unknown
            return
        }
        menuBarVisibility = menuBarVisibilityProvider() ? .visible : .hidden
    }

    func report(
        availability: PlayerAvailability,
        automationPermission: AutomationPermission,
        playbackPhase: PlaybackPhase,
        launchAtLogin: LaunchAtLoginStatus,
        localAutomation: String = "Off"
    ) -> String {
        L10n.format(
            "diagnostics.report",
            fallback: Self.englishReportFormat,
            version,
            build,
            operatingSystem,
            availability.reportValue,
            automationPermission.reportValue,
            playbackPhase.rawValue,
            menuBarVisibility.reportValue,
            launchAtLogin.label,
            localAutomation
        )
    }

    func copyReport(
        availability: PlayerAvailability,
        automationPermission: AutomationPermission,
        playbackPhase: PlaybackPhase,
        launchAtLogin: LaunchAtLoginStatus,
        localAutomation: String = "Off"
    ) {
        refresh()
        let value = report(
            availability: availability,
            automationPermission: automationPermission,
            playbackPhase: playbackPhase,
            launchAtLogin: launchAtLogin,
            localAutomation: localAutomation
        )
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let didCopy = pasteboard.setString(value, forType: .string)
        showFeedback(L10n.string(didCopy ? "Diagnostics copied" : "Copy failed"))
    }

    private func showFeedback(_ message: String) {
        feedbackTask?.cancel()
        copyFeedback = message
        feedbackTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
            self?.copyFeedback = nil
        }
    }

    private static let englishReportFormat = """
    MenuMusic Diagnostics
    Version: %@ (%@)
    macOS: %@
    Spotify: %@
    Automation: %@
    Playback: %@
    Menu bar item: %@
    Launch at login: %@
    Local automation: %@
    Input controls: Mouse wheel, middle/side buttons, trackpad scroll, inward pinch and horizontal swipe
    Privacy: No account tokens, playback history, track titles, usernames, or file paths included
    """
}

private extension PlayerAvailability {
    var reportValue: String {
        switch self {
        case .unknown: L10n.string("Checking")
        case .notInstalled: L10n.string("Not installed")
        case .notRunning: L10n.string("Installed, not running")
        case .running: L10n.string("Installed and running")
        }
    }
}

private extension AutomationPermission {
    var reportValue: String {
        switch self {
        case .notRequested: L10n.string("Not requested")
        case .authorized: L10n.string("Authorized")
        case .denied: L10n.string("Denied")
        }
    }
}
