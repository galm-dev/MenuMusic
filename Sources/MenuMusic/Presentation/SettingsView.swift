import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PlaybackStore
    @StateObject private var launchAtLogin: LaunchAtLoginController

    init(store: PlaybackStore) {
        self.store = store
        _launchAtLogin = StateObject(wrappedValue: LaunchAtLoginController())
    }

    init(store: PlaybackStore, launchAtLogin: LaunchAtLoginController) {
        self.store = store
        _launchAtLogin = StateObject(wrappedValue: launchAtLogin)
    }

    var body: some View {
        Form {
            Section("General") {
                Toggle(
                    "Launch MenuMusic at login",
                    isOn: Binding(
                        get: { launchAtLogin.isOn },
                        set: { launchAtLogin.setEnabled($0) }
                    )
                )
                .accessibilityHint("Starts MenuMusic automatically after you sign in to this Mac")

                LabeledContent("Login Item Status", value: launchAtLogin.status.label)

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
            }

            Section("Playback") {
                Picker("Preferred volume target", selection: $store.preferredVolumeTarget) {
                    ForEach(PreferredVolumeTarget.allCases) { target in
                        Text(target.label).tag(target)
                    }
                }
                LabeledContent("Spotify Automation", value: store.permission.rawValue.capitalized)
            }

            Text("Shortcuts and diagnostics are being added incrementally after the core player controls.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 460)
        .frame(minHeight: 310)
        .onAppear { launchAtLogin.refresh() }
    }
}
