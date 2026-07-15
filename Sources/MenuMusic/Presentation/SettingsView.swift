import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PlaybackStore

    var body: some View {
        Form {
            Picker("Preferred volume target", selection: $store.preferredVolumeTarget) {
                ForEach(PreferredVolumeTarget.allCases) { target in
                    Text(target.label).tag(target)
                }
            }
            LabeledContent("Spotify Automation", value: store.permission.rawValue.capitalized)
            Text("Global shortcuts and launch at login will arrive after the core player has survived daily-use testing.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 440)
        .frame(minHeight: 220)
    }
}
