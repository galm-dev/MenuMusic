import AppKit
import SwiftUI

struct PlaybackPopoverView: View {
    @ObservedObject var store: PlaybackStore
    var showMiniPlayer: () -> Void = {}
    var showSettings: () -> Void = {}
    @State private var seeking = false
    @State private var draftPosition = 0.0
    @State private var seekGeneration = 0
    @State private var draftSpotifyVolume: Double?
    @State private var draftSystemVolume: Double?

    var body: some View {
        Group {
            switch store.phase {
            case .unavailable: unavailableView
            case .permissionRequired: permissionView
            case .transientError: errorView
            case .idle: emptyView
            case .paused, .playing: playerView
            }
        }
        .padding(18)
        .frame(width: 360)
        .task { store.start() }
    }

    private var unavailableView: some View {
        emptyState(
            symbol: "music.note",
            title: "Spotify is not running",
            detail: store.errorMessage ?? "Open Spotify, then return here to connect.",
            actionTitle: "Open Spotify",
            action: store.openSpotify
        )
    }

    private var permissionView: some View {
        VStack(spacing: 14) {
            Image(systemName: "lock.shield")
                .font(.system(size: 34))
                .foregroundStyle(.green)
            Text("Control Spotify locally")
                .font(.headline)
            Text("MenuMusic only needs Automation access to read playback and send controls. No account, analytics, microphone, or screen access.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button(store.permission == .denied ? "Request Access Again" : "Request Access") {
                Task { await store.requestAccess() }
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            if store.permission == .denied {
                Button("Open System Settings") { store.openAutomationSettings() }
                    .buttonStyle(.link)
            }
        }
        .padding(.vertical, 12)
    }

    private var errorView: some View {
        emptyState(
            symbol: "exclamationmark.arrow.triangle.2.circlepath",
            title: "Spotify is not responding",
            detail: store.errorMessage ?? "The last command could not be completed.",
            actionTitle: "Retry",
            action: { Task { await store.refresh() } }
        )
    }

    private var emptyView: some View {
        emptyState(
            symbol: "music.note.list",
            title: "Nothing playing",
            detail: "Start something in Spotify and it will appear here.",
            actionTitle: "Open Spotify",
            action: store.openSpotify
        )
    }

    private var playerView: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 14) {
                ArtworkView(url: store.snapshot.track?.artworkURL, size: 86)
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.snapshot.track?.title ?? "Unknown track")
                        .font(.headline)
                        .lineLimit(2)
                    Text(store.snapshot.track?.artist ?? "Unknown artist")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(store.snapshot.track?.album ?? "")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            progressView
            PlaybackControls(store: store)
            Divider()
            volumeRow(
                label: "Spotify",
                value: store.snapshot.playerVolume,
                draft: $draftSpotifyVolume,
                enabled: store.snapshot.capabilities.canSetPlayerVolume,
                commit: store.setSpotifyVolume
            )
            volumeRow(
                label: store.systemAudio.deviceName,
                value: store.systemAudio.volume,
                draft: $draftSystemVolume,
                enabled: store.systemAudio.canSetVolume,
                commit: store.setSystemVolume
            )
            if let error = store.errorMessage {
                Text(error).font(.caption).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
            }
            HStack {
                Button("Open Spotify") { store.openSpotify() }
                Spacer()
                Menu {
                    Button("Show Mini Player", action: showMiniPlayer)
                    Button("Settings", action: showSettings)
                    Divider()
                    Button("Quit MenuMusic") { NSApplication.shared.terminate(nil) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
        }
    }

    private var progressView: some View {
        VStack(spacing: 2) {
            Slider(
                value: Binding(
                    get: { seeking ? draftPosition : store.snapshot.position },
                    set: { draftPosition = $0 }
                ),
                in: 0...max(store.snapshot.track?.duration ?? 1, 1),
                onEditingChanged: { editing in
                    if editing {
                        seekGeneration += 1
                        seeking = true
                        draftPosition = store.snapshot.position
                    } else {
                        let target = draftPosition
                        let generation = seekGeneration
                        Task {
                            await store.seek(to: target)
                            guard seekGeneration == generation else { return }
                            seeking = false
                        }
                    }
                }
            )
            .disabled(!store.snapshot.capabilities.canSeek)
            .accessibilityLabel("Playback position")
            HStack {
                Text(DurationFormatter.string(from: seeking ? draftPosition : store.snapshot.position))
                Spacer()
                Text(DurationFormatter.string(from: store.snapshot.track?.duration ?? 0))
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
    }

    private func volumeRow(
        label: String,
        value: Double,
        draft: Binding<Double?>,
        enabled: Bool,
        commit: @escaping @MainActor (Double) async -> Void
    ) -> some View {
        let displayedValue = draft.wrappedValue ?? value
        return HStack(spacing: 9) {
            Text(label).font(.caption).frame(width: 82, alignment: .leading).lineLimit(1)
            Image(systemName: enabled ? "speaker.wave.2.fill" : "speaker.slash.fill")
                .foregroundStyle(.secondary)
            Slider(
                value: Binding(
                    get: { draft.wrappedValue ?? value },
                    set: { draft.wrappedValue = $0 }
                ),
                in: 0...1,
                onEditingChanged: { editing in
                    if editing {
                        draft.wrappedValue = value
                    } else if let committedValue = draft.wrappedValue {
                        draft.wrappedValue = nil
                        Task { await commit(committedValue) }
                    }
                }
            )
                .disabled(!enabled)
                .accessibilityLabel("\(label) volume")
            Text("\(Int((displayedValue * 100).rounded()))%")
                .font(.caption.monospacedDigit())
                .frame(width: 34, alignment: .trailing)
        }
        .help(enabled ? "Adjust \(label) volume" : "Volume is controlled by this device")
    }

    private func emptyState(
        symbol: String,
        title: String,
        detail: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 34)).foregroundStyle(.secondary)
            Text(title).font(.headline)
            Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(actionTitle, action: action).buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 18)
    }
}
