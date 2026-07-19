import Testing
@testable import MenuMusic

@Test @MainActor func diagnosticsReportIsUsefulAndPrivacySafe() {
    let diagnostics = AppDiagnosticsController(
        version: "1.2.3",
        build: "42",
        operatingSystem: "macOS Test"
    )
    diagnostics.configureMenuBarVisibilityProvider { true }

    let report = diagnostics.report(
        availability: .running,
        automationPermission: .authorized,
        playbackPhase: .playing,
        launchAtLogin: .enabled,
        localAutomation: "Scheduled; Schedule: 22:00–07:00; Action: Pause Spotify"
    )

    #expect(report.contains("Version: 1.2.3 (42)"))
    #expect(report.contains("Spotify: Installed and running"))
    #expect(report.contains("Automation: Authorized"))
    #expect(report.contains("Menu bar item: Visible"))
    #expect(report.contains("Launch at login: On"))
    #expect(report.contains("Local automation: Scheduled"))
    #expect(report.contains("No account tokens"))
}

@Test @MainActor func diagnosticsReportRepresentsIncompleteSetup() {
    let diagnostics = AppDiagnosticsController(
        version: "Development",
        build: "Unknown",
        operatingSystem: "macOS Test"
    )
    diagnostics.configureMenuBarVisibilityProvider { false }

    let report = diagnostics.report(
        availability: .notRunning,
        automationPermission: .notRequested,
        playbackPhase: .unavailable,
        launchAtLogin: .disabled
    )

    #expect(report.contains("Spotify: Installed, not running"))
    #expect(report.contains("Automation: Not requested"))
    #expect(report.contains("Menu bar item: Not visible"))
}
