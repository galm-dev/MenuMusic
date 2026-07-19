import AppIntents

struct PlayPauseSpotifyIntent: AppIntent {
    static let title: LocalizedStringResource = "Play or Pause Spotify"
    static let description = IntentDescription("Toggle Spotify playback from MenuMusic.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.playPause()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "Spotify playback toggled."))
    }
}

struct NextSpotifyTrackIntent: AppIntent {
    static let title: LocalizedStringResource = "Next Spotify Track"
    static let description = IntentDescription("Skip to the next Spotify track from MenuMusic.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.next()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "Skipped to the next track."))
    }
}

struct PreviousSpotifyTrackIntent: AppIntent {
    static let title: LocalizedStringResource = "Previous Spotify Track"
    static let description = IntentDescription("Return to the previous Spotify track from MenuMusic.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.previous()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "Returned to the previous track."))
    }
}

struct SetSpotifyVolumeIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Spotify Volume"
    static let description = IntentDescription("Set Spotify's own volume without changing the Mac output volume.")
    static let openAppWhenRun = false

    @Parameter(
        title: "Volume",
        description: "A value from 0 to 100 percent.",
        default: 50,
        controlStyle: .field,
        inclusiveRange: (0, 100)
    )
    var percent: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Set Spotify volume to \(\.$percent) percent")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.setSpotifyVolume(percent: percent)
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "Spotify volume updated."))
    }
}

struct OpenMenuMusicPlayerIntent: AppIntent {
    static let title: LocalizedStringResource = "Open MenuMusic Player"
    static let description = IntentDescription("Open the MenuMusic player from the menu bar.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.presentPlayer()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "MenuMusic player opened."))
    }
}

struct OpenMenuMusicMiniPlayerIntent: AppIntent {
    static let title: LocalizedStringResource = "Open MenuMusic Mini Player"
    static let description = IntentDescription("Open the floating MenuMusic mini player.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.presentMiniPlayer()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "MenuMusic mini player opened."))
    }
}

struct CopyCurrentSpotifyTrackIntent: AppIntent {
    static let title: LocalizedStringResource = "Copy Current Spotify Track"
    static let description = IntentDescription("Copy the current track and artist to the clipboard.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.copyCurrentTrack()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "Current track copied."))
    }
}

struct StartMenuMusicQuietModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Start MenuMusic Quiet Mode"
    static let description = IntentDescription("Apply the local Spotify action configured in MenuMusic.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.startQuietMode()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "MenuMusic quiet mode started."))
    }
}

struct EndMenuMusicQuietModeIntent: AppIntent {
    static let title: LocalizedStringResource = "End MenuMusic Quiet Mode"
    static let description = IntentDescription("End MenuMusic quiet mode and safely restore Spotify when appropriate.")
    static let openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let outcome = await MenuMusicIntentBridge.shared.endQuietMode()
        return .result(dialog: MenuMusicIntentDialogs.dialog(for: outcome, success: "MenuMusic quiet mode ended."))
    }
}

private enum MenuMusicIntentDialogs {
    static func dialog(for outcome: IntentCommandOutcome, success: IntentDialog) -> IntentDialog {
        switch outcome {
        case .success:
            success
        case .spotifyNotInstalled:
            "Spotify Desktop is not installed."
        case .spotifyNotRunning:
            "Open Spotify and try again."
        case .automationRequired:
            "Open MenuMusic and allow Spotify Automation first."
        case .noTrack:
            "There is no current Spotify track."
        case .failed:
            "MenuMusic couldn't complete the action."
        }
    }
}
