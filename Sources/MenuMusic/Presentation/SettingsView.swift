import AppKit
import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PlaybackStore
    @ObservedObject var diagnostics: AppDiagnosticsController
    @ObservedObject var localAutomation: LocalAutomationController
    @ObservedObject var spotifyAccount: SpotifyAccountController
    @StateObject private var launchAtLogin: LaunchAtLoginController

    init(
        store: PlaybackStore,
        diagnostics: AppDiagnosticsController,
        localAutomation: LocalAutomationController,
        spotifyAccount: SpotifyAccountController
    ) {
        self.store = store
        self.diagnostics = diagnostics
        self.localAutomation = localAutomation
        self.spotifyAccount = spotifyAccount
        _launchAtLogin = StateObject(wrappedValue: LaunchAtLoginController())
    }

    init(
        store: PlaybackStore,
        diagnostics: AppDiagnosticsController,
        launchAtLogin: LaunchAtLoginController,
        localAutomation: LocalAutomationController,
        spotifyAccount: SpotifyAccountController
    ) {
        self.store = store
        self.diagnostics = diagnostics
        self.localAutomation = localAutomation
        self.spotifyAccount = spotifyAccount
        _launchAtLogin = StateObject(wrappedValue: launchAtLogin)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                readinessSection
                spotifyAccountSection
                preferencesSection
                localAutomationSection
                diagnosticsSection
            }
            .padding(24)
        }
        .frame(width: 560)
        .frame(minHeight: 620)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            launchAtLogin.refresh()
            diagnostics.refresh()
        }
    }

    private var spotifyAccountSection: some View {
        SettingsCard(
            title: "Spotify account",
            subtitle: "Connect only to save or remove the current track from Your Library. Playback control stays local."
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    TextField(
                        "Spotify Client ID",
                        text: Binding(
                            get: { spotifyAccount.clientID },
                            set: { spotifyAccount.updateClientID($0) }
                        )
                    )
                    .textFieldStyle(.roundedBorder)
                    .disabled(spotifyAccount.state == .authorizing || spotifyAccount.isConnected)
                    .accessibilityHint("Stored only on this Mac")

                    if spotifyAccount.isConnected {
                        Button("Disconnect") { spotifyAccount.disconnect() }
                            .controlSize(.small)
                    } else {
                        Button(L10n.string(spotifyAccount.state == .authorizing ? "Waiting for Spotify" : "Connect")) {
                            spotifyAccount.connect()
                        }
                        .controlSize(.small)
                        .disabled(spotifyAccount.clientID.isEmpty || spotifyAccount.state == .authorizing)
                    }
                }

                HStack(spacing: 8) {
                    Label(
                        spotifyAccountStatus,
                        systemImage: spotifyAccount.isConnected
                            ? "checkmark.circle.fill"
                            : "person.crop.circle.badge.questionmark"
                    )
                    .font(.caption.weight(.medium))
                    .foregroundStyle(spotifyAccount.isConnected ? MenuMusicStyle.accent : .secondary)
                    Spacer()
                    Button("Spotify Developer Dashboard") {
                        if let url = URL(string: "https://developer.spotify.com/dashboard") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }

                HStack(spacing: 6) {
                    Text("Redirect URI")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(SpotifyAccountController.redirectURI)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }

                if let errorMessage = spotifyAccount.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private var spotifyAccountStatus: String {
        switch spotifyAccount.state {
        case .notConfigured: L10n.string("Client ID required")
        case .disconnected: L10n.string("Not connected")
        case .authorizing: L10n.string("Waiting for Spotify approval")
        case .connected: L10n.string("Connected for Your Library")
        }
    }

    private var localAutomationSection: some View {
        SettingsCard(
            title: "Quiet mode",
            subtitle: "Apply a reversible Spotify action on a schedule or from Shortcuts."
        ) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Toggle(
                        "Daily schedule",
                        isOn: Binding(
                            get: { localAutomation.configuration.scheduleEnabled },
                            set: { localAutomation.setScheduleEnabled($0) }
                        )
                    )

                    Spacer()

                    Text(localAutomation.statusLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(localAutomation.isActive ? MenuMusicStyle.accent : .secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            (localAutomation.isActive ? MenuMusicStyle.accent : Color.secondary).opacity(0.12),
                            in: Capsule()
                        )
                }

                HStack(spacing: 16) {
                    DatePicker(
                        "From",
                        selection: Binding(
                            get: { localAutomation.date(for: localAutomation.configuration.startMinute) },
                            set: { localAutomation.setStartDate($0) }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    DatePicker(
                        "Until",
                        selection: Binding(
                            get: { localAutomation.date(for: localAutomation.configuration.endMinute) },
                            set: { localAutomation.setEndDate($0) }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                }
                .disabled(!localAutomation.configuration.scheduleEnabled)

                Divider()

                Picker(
                    "Action",
                    selection: Binding(
                        get: { localAutomation.configuration.action },
                        set: { localAutomation.setAction($0) }
                    )
                ) {
                    ForEach(LocalAutomationAction.allCases) { action in
                        Text(action.label).tag(action)
                    }
                }
                .disabled(localAutomation.isActive)

                if localAutomation.configuration.action == .setSpotifyVolume {
                    HStack {
                        Text("Spotify volume")
                        Slider(
                            value: Binding(
                                get: { Double(localAutomation.configuration.targetVolumePercent) },
                                set: { localAutomation.setTargetVolumePercent(Int($0.rounded())) }
                            ),
                            in: 0...100,
                            step: 1
                        )
                        .disabled(localAutomation.isActive)
                        Text("\(localAutomation.configuration.targetVolumePercent)%")
                            .font(.callout.monospacedDigit())
                            .frame(width: 42, alignment: .trailing)
                    }
                }

                HStack(alignment: .center, spacing: 12) {
                    Button(localAutomation.shortcutActive ? "End now" : "Start now") {
                        Task {
                            _ = await localAutomation.setShortcutActive(!localAutomation.shortcutActive)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(localAutomation.isApplying)

                    Text("Use the Start/End Quiet Mode actions in Shortcuts workflows; the daily schedule runs locally on this Mac.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let event = localAutomation.lastEvent {
                    Label(event, systemImage: localAutomation.errorMessage == nil ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(localAutomation.errorMessage == nil ? MenuMusicStyle.accent : .orange)
                }

                if let error = localAutomation.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "music.note.house.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(MenuMusicStyle.accent.gradient, in: RoundedRectangle(cornerRadius: 14))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("Setup & Diagnostics")
                    .font(.title2.weight(.semibold))
                Text("A local health check for Spotify, Automation, and your menu bar controls.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var readinessSection: some View {
        SettingsCard(title: "Ready to play", subtitle: readinessSubtitle) {
            VStack(spacing: 0) {
                DiagnosticsStatusRow(
                    icon: "music.note",
                    title: "Spotify",
                    detail: spotifyDetail,
                    status: spotifyStatus,
                    tint: spotifyTint,
                    actionTitle: spotifyActionTitle,
                    action: spotifyAction
                )
                Divider().padding(.leading, 48)
                DiagnosticsStatusRow(
                    icon: "lock.open.fill",
                    title: "Automation",
                    detail: automationDetail,
                    status: automationStatus,
                    tint: automationTint,
                    actionTitle: automationActionTitle,
                    action: automationAction
                )
                Divider().padding(.leading, 48)
                DiagnosticsStatusRow(
                    icon: "menubar.rectangle",
                    title: "Menu bar item",
                    detail: menuBarDetail,
                    status: menuBarStatus,
                    tint: menuBarTint
                )
                Divider().padding(.leading, 48)
                DiagnosticsStatusRow(
                    icon: "cursorarrow.motionlines",
                    title: "Mouse & trackpad",
                    detail: "Scroll adjusts Spotify volume; pinch toggles playback; swipe or side buttons skip tracks.",
                    status: "Ready",
                    tint: MenuMusicStyle.accent
                )
            }
        }
    }

    private var preferencesSection: some View {
        SettingsCard(title: "Preferences") {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Toggle(
                        "Launch MenuMusic at login",
                        isOn: Binding(
                            get: { launchAtLogin.isOn },
                            set: { launchAtLogin.setEnabled($0) }
                        )
                    )
                    .accessibilityHint("Starts MenuMusic automatically after you sign in to this Mac")

                    Spacer()

                    Text(launchAtLogin.status.label)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                if launchAtLogin.status == .requiresApproval {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("macOS requires approval before MenuMusic can launch automatically.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Open Login Items Settings") { launchAtLogin.openSettings() }
                    }
                }

                if let errorMessage = launchAtLogin.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                Divider()

                Picker("Preferred volume target", selection: $store.preferredVolumeTarget) {
                    ForEach(PreferredVolumeTarget.allCases) { target in
                        Text(target.label).tag(target)
                    }
                }
            }
        }
    }

    private var diagnosticsSection: some View {
        SettingsCard(
            title: "Support snapshot",
            subtitle: L10n.format(
                "Version %@ (%@) · %@",
                diagnostics.version,
                diagnostics.build,
                diagnostics.operatingSystem
            )
        ) {
            VStack(alignment: .leading, spacing: 12) {
                Text("The report excludes account tokens, playback history, track titles, usernames, and file paths.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Button {
                        diagnostics.copyReport(
                            availability: store.availability,
                            automationPermission: store.permission,
                            playbackPhase: store.phase,
                            launchAtLogin: launchAtLogin.status,
                            localAutomation: localAutomation.reportValue
                        )
                    } label: {
                        Label("Copy Diagnostics", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(MenuMusicStyle.accent)
                    .keyboardShortcut("d", modifiers: [.command, .shift])

                    if let feedback = diagnostics.copyFeedback {
                        Label(feedback, systemImage: "checkmark.circle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(MenuMusicStyle.accent)
                            .transition(.opacity)
                    }
                }
            }
        }
    }

    private var readinessSubtitle: String {
        if store.availability == .running,
           store.permission == .authorized,
           diagnostics.menuBarVisibility == .visible {
            return "Everything required for daily control is available."
        }
        return "Finish the items below to get the complete MenuMusic experience."
    }

    private var spotifyDetail: String {
        switch store.availability {
        case .unknown: "Checking whether Spotify is installed."
        case .notInstalled: "Spotify Desktop is required for local playback control."
        case .notRunning: "Spotify is installed and ready to open."
        case .running: "Spotify Desktop is installed and running."
        }
    }

    private var spotifyStatus: String {
        switch store.availability {
        case .unknown: "Checking"
        case .notInstalled: "Missing"
        case .notRunning: "Not running"
        case .running: "Running"
        }
    }

    private var spotifyTint: Color {
        switch store.availability {
        case .running: MenuMusicStyle.accent
        case .notRunning, .unknown: .orange
        case .notInstalled: .red
        }
    }

    private var spotifyActionTitle: String? {
        switch store.availability {
        case .notRunning: "Open Spotify"
        default: nil
        }
    }

    private var spotifyAction: (() -> Void)? {
        guard spotifyActionTitle != nil else { return nil }
        return { store.openSpotify() }
    }

    private var automationDetail: String {
        switch store.permission {
        case .notRequested: "Allow local Apple Events so MenuMusic can read and control Spotify."
        case .authorized: "Local Spotify control is authorized."
        case .denied: "Access was denied. You can request it again or review Privacy settings."
        }
    }

    private var automationStatus: String {
        switch store.permission {
        case .notRequested: "Not requested"
        case .authorized: "Authorized"
        case .denied: "Denied"
        }
    }

    private var automationTint: Color {
        store.permission == .authorized ? MenuMusicStyle.accent : .orange
    }

    private var automationActionTitle: String? {
        switch store.permission {
        case .notRequested: "Request Access"
        case .denied: "Privacy Settings"
        case .authorized: nil
        }
    }

    private var automationAction: (() -> Void)? {
        switch store.permission {
        case .notRequested:
            return { Task { await store.requestAccess() } }
        case .denied:
            return { store.openAutomationSettings() }
        case .authorized:
            return nil
        }
    }

    private var menuBarDetail: String {
        switch diagnostics.menuBarVisibility {
        case .unknown: "MenuMusic could not verify the current item state."
        case .visible: "The MenuMusic control is available in the macOS menu bar."
        case .hidden: "Enable MenuMusic under System Settings → Menu Bar."
        }
    }

    private var menuBarStatus: String {
        switch diagnostics.menuBarVisibility {
        case .unknown: "Unknown"
        case .visible: "Visible"
        case .hidden: "Hidden"
        }
    }

    private var menuBarTint: Color {
        diagnostics.menuBarVisibility == .visible ? MenuMusicStyle.accent : .orange
    }
}

private struct SettingsCard<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var content: Content

    init(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.string(title))
                    .font(.headline)
                if let subtitle {
                    Text(L10n.string(subtitle))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(16)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color(nsColor: .separatorColor).opacity(0.55), lineWidth: 1)
        }
    }
}

private struct DiagnosticsStatusRow: View {
    let icon: String
    let title: String
    let detail: String
    let status: String
    let tint: Color
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        Group {
            if action == nil {
                rowContent
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L10n.string(title))
                    .accessibilityValue(L10n.string(status))
                    .accessibilityHint(L10n.string(detail))
            } else {
                rowContent
            }
        }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.14), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.string(title))
                    .font(.callout.weight(.medium))
                Text(L10n.string(detail))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 10)

            if let actionTitle, let action {
                Button(L10n.string(actionTitle), action: action)
                    .controlSize(.small)
            } else {
                Text(L10n.string(status))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(tint.opacity(0.12), in: Capsule())
            }
        }
        .padding(.vertical, 9)
    }
}
