import AppKit
import SwiftUI

struct PlaybackPopoverView: View {
    @ObservedObject var store: PlaybackStore
    @ObservedObject var spotifyAccount: SpotifyAccountController
    var showMiniPlayer: () -> Void = {}
    var showHistory: () -> Void = {}
    var showSettings: () -> Void = {}

    @State private var seeking = false
    @State private var draftPosition = 0.0
    @State private var seekGeneration = 0
    @State private var draftSpotifyVolume: Double?
    @State private var draftSystemVolume: Double?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch store.phase {
            case .unavailable:
                unavailableView
            case .permissionRequired:
                permissionView
            case .transientError:
                if store.snapshot.track == nil {
                    errorState
                } else {
                    playbackView(showingError: true)
                }
            case .idle:
                playbackView(showingError: false)
            case .paused, .playing:
                playbackView(showingError: false)
            }
        }
        .frame(width: MenuMusicStyle.popoverWidth)
        .background(MenuMusicSurface())
        .fixedSize(horizontal: false, vertical: true)
        .overlay(alignment: .topTrailing) {
            if let feedback = store.trackActionFeedback {
                TrackActionFeedbackView(message: feedback)
                    .padding(12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: store.trackActionFeedback)
        .task { store.start() }
    }

    private var unavailableView: some View {
        emptyState(
            symbol: "waveform.slash",
            title: "Spotify isn't running",
            detail: store.errorMessage ?? "Open Spotify to control playback from your menu bar.",
            actionTitle: "Open Spotify",
            action: store.openSpotify
        )
    }

    private var permissionView: some View {
        VStack(spacing: 0) {
            stateSymbol("lock.shield")
                .padding(.bottom, 14)

            Text("Allow MenuMusic to control Spotify")
                .font(.system(size: 14, weight: .semibold))
                .multilineTextAlignment(.center)

            Text("macOS will ask once for Automation access to Spotify — nothing else. Everything stays on this Mac.")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.top, 7)
                .padding(.horizontal, 18)

            HStack(spacing: 9) {
                Button(L10n.string(store.permission == .denied ? "Request Again" : "Request Access")) {
                    Task { await store.requestAccess() }
                }
                .buttonStyle(.borderedProminent)
                .tint(MenuMusicStyle.accent)

                if store.permission == .denied {
                    Button("Privacy Settings") { store.openAutomationSettings() }
                        .buttonStyle(.bordered)
                }
            }
            .padding(.top, 16)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 28)
    }

    private var errorState: some View {
        emptyState(
            symbol: "arrow.triangle.2.circlepath",
            title: "Spotify isn't responding",
            detail: store.errorMessage ?? "The last command could not be completed.",
            actionTitle: "Retry",
            action: { Task { await store.refresh() } }
        )
    }

    private func playbackView(showingError: Bool) -> some View {
        let hasTrack = store.snapshot.track != nil
        let hasInlineError = showingError || store.errorMessage != nil

        return VStack(spacing: 0) {
            nowPlayingHero(hasTrack: hasTrack)
                .padding(.horizontal, MenuMusicStyle.contentInset)
                .padding(.top, MenuMusicStyle.contentInset)

            progressView(hasTrack: hasTrack)
                .padding(.horizontal, MenuMusicStyle.contentInset)
                .padding(.top, 16)

            PlaybackControls(
                store: store,
                enabled: hasTrack && !showingError
            )
            .padding(.top, 8)
            .padding(.bottom, hasInlineError ? 10 : 14)

            if hasInlineError {
                inlineErrorBanner
                    .padding(.horizontal, MenuMusicStyle.contentInset)
                    .padding(.bottom, 14)
            }

            QuietDivider()

            VStack(spacing: 0) {
                volumeRow(
                    label: "Spotify",
                    symbol: "waveform",
                    value: store.snapshot.playerVolume,
                    draft: $draftSpotifyVolume,
                    enabled: store.snapshot.capabilities.canSetPlayerVolume,
                    commit: store.setSpotifyVolume
                )
                volumeRow(
                    label: store.systemAudio.deviceName,
                    symbol: systemAudioSymbol,
                    value: store.systemAudio.volume,
                    draft: $draftSystemVolume,
                    enabled: store.systemAudio.canSetVolume,
                    commit: store.setSystemVolume
                )
                if !store.systemAudio.canSetVolume {
                    Text("Volume is controlled by this output device.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.leading, 105)
                        .padding(.bottom, 5)
                }
            }
            .padding(.horizontal, MenuMusicStyle.contentInset)
            .padding(.vertical, 9)

            QuietDivider()
            footer
        }
    }

    private func nowPlayingHero(hasTrack: Bool) -> some View {
        HStack(spacing: 14) {
            ArtworkView(url: store.snapshot.track?.artworkURL, size: MenuMusicStyle.artworkSize)

            VStack(alignment: .leading, spacing: 3) {
                Text(store.snapshot.track?.title ?? L10n.string("Nothing playing"))
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(2)
                    .foregroundStyle(.primary)

                Text(store.snapshot.track?.artist ?? L10n.string("Pick a track in Spotify to get started."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(hasTrack ? 1 : 2)

                if hasTrack {
                    Text(store.snapshot.track?.album ?? "")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                SpotifyLikeButton(account: spotifyAccount, track: store.snapshot.track)
                TrackActionsMenu(store: store)
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .frame(height: MenuMusicStyle.artworkSize)
    }

    private func progressView(hasTrack: Bool) -> some View {
        VStack(spacing: 5) {
            Slider(
                value: Binding(
                    get: { seeking ? draftPosition : store.snapshot.position },
                    set: { draftPosition = $0 }
                ),
                in: 0...max(store.snapshot.track?.duration ?? 1, 1),
                onEditingChanged: handleSeekEditing
            )
            .controlSize(.small)
            .tint(store.phase == .playing || seeking ? MenuMusicStyle.accent : Color.secondary)
            .disabled(!hasTrack || !store.snapshot.capabilities.canSeek || store.phase == .transientError)
            .accessibilityLabel("Playback position")
            .accessibilityValue(
                L10n.format(
                    "%@ of %@",
                    DurationFormatter.string(from: seeking ? draftPosition : store.snapshot.position),
                    DurationFormatter.string(from: store.snapshot.track?.duration ?? 0)
                )
            )

            HStack {
                Text(DurationFormatter.string(from: hasTrack ? (seeking ? draftPosition : store.snapshot.position) : 0))
                Spacer()
                Text(DurationFormatter.string(from: store.snapshot.track?.duration ?? 0))
            }
            .font(.system(size: 10.5).monospacedDigit())
            .foregroundStyle(.tertiary)
        }
    }

    private func handleSeekEditing(_ editing: Bool) {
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

    private func volumeRow(
        label: String,
        symbol: String,
        value: Double,
        draft: Binding<Double?>,
        enabled: Bool,
        commit: @escaping @MainActor (Double) async -> Void
    ) -> some View {
        let displayedValue = draft.wrappedValue ?? value

        return HStack(spacing: 9) {
            HStack(spacing: 7) {
                Image(systemName: enabled ? symbol : "speaker.slash.fill")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                Text(L10n.string(label))
                    .font(.system(size: 11.5, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(width: 98, alignment: .leading)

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
            .controlSize(.small)
            .tint(enabled ? MenuMusicStyle.accent : Color.secondary)
            .disabled(!enabled)
            .accessibilityLabel(L10n.format("%@ volume", label))
            .accessibilityValue(L10n.format("%d percent", Int((displayedValue * 100).rounded())))

            Text(enabled ? "\(Int((displayedValue * 100).rounded()))%" : "—")
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(enabled ? .primary : .tertiary)
                .frame(width: 34, alignment: .trailing)
        }
        .frame(height: 34)
        .help(
            enabled
                ? L10n.format("Adjust %@ volume", label)
                : L10n.string("Volume is controlled by this output device")
        )
    }

    private var inlineErrorBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
            Text(store.errorMessage ?? L10n.string("Spotify isn't responding."))
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 6)
            Button("Retry") { Task { await store.refresh() } }
                .buttonStyle(.plain)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(MenuMusicStyle.accent)
        }
        .padding(.horizontal, 10)
        .frame(height: 34)
        .background(Color.orange.opacity(0.09), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Button { store.openSpotify() } label: {
                HStack(spacing: 5) {
                    Text("Open Spotify")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 8.5, weight: .semibold))
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            Menu {
                Button("Playback History", action: showHistory)
                Button("Show Mini Player", action: showMiniPlayer)
                Button("Settings", action: showSettings)
                Divider()
                Button("Quit MenuMusic") { NSApplication.shared.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("More options")
            .accessibilityLabel("More options")
        }
        .padding(.leading, MenuMusicStyle.contentInset)
        .padding(.trailing, 10)
        .frame(height: 42)
    }

    private func emptyState(
        symbol: String,
        title: String,
        detail: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 0) {
            stateSymbol(symbol)
                .padding(.bottom, 14)
            Text(L10n.string(title))
                .font(.system(size: 14, weight: .semibold))
            Text(L10n.string(detail))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .padding(.top, 7)
            Button(L10n.string(actionTitle), action: action)
                .buttonStyle(.borderedProminent)
                .tint(MenuMusicStyle.accent)
                .padding(.top, 16)
        }
        .padding(.horizontal, 34)
        .padding(.vertical, 28)
    }

    private func stateSymbol(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: 46, height: 46)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .accessibilityHidden(true)
    }

    private var systemAudioSymbol: String {
        let name = store.systemAudio.deviceName.lowercased()
        if name.contains("headphone") || name.contains("airpods") || name.contains("buds") {
            return "headphones"
        }
        return store.systemAudio.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill"
    }
}
