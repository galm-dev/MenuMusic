@preconcurrency import AppKit
import Combine
import Foundation

enum MenuBarVisibility: Sendable, Equatable {
    case unknown
    case visible
    case hidden

    var reportValue: String {
        switch self {
        case .unknown: "Unknown"
        case .visible: "Visible"
        case .hidden: "Not visible"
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
        launchAtLogin: LaunchAtLoginStatus
    ) -> String {
        """
        MenuMusic Diagnostics
        Version: \(version) (\(build))
        macOS: \(operatingSystem)
        Spotify: \(availability.reportValue)
        Automation: \(automationPermission.reportValue)
        Playback: \(playbackPhase.rawValue)
        Menu bar item: \(menuBarVisibility.reportValue)
        Launch at login: \(launchAtLogin.label)
        Input controls: Mouse wheel, middle/side buttons, trackpad scroll and horizontal swipe
        Privacy: No account tokens, playback history, track titles, usernames, or file paths included
        """
    }

    func copyReport(
        availability: PlayerAvailability,
        automationPermission: AutomationPermission,
        playbackPhase: PlaybackPhase,
        launchAtLogin: LaunchAtLoginStatus
    ) {
        refresh()
        let value = report(
            availability: availability,
            automationPermission: automationPermission,
            playbackPhase: playbackPhase,
            launchAtLogin: launchAtLogin
        )
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let didCopy = pasteboard.setString(value, forType: .string)
        showFeedback(didCopy ? "Diagnostics copied" : "Copy failed")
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
}

private extension PlayerAvailability {
    var reportValue: String {
        switch self {
        case .unknown: "Checking"
        case .notInstalled: "Not installed"
        case .notRunning: "Installed, not running"
        case .running: "Installed and running"
        }
    }
}

private extension AutomationPermission {
    var reportValue: String {
        switch self {
        case .notRequested: "Not requested"
        case .authorized: "Authorized"
        case .denied: "Denied"
        }
    }
}
