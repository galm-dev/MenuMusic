import SwiftUI

struct SpotifyLikeButton: View {
    @ObservedObject var account: SpotifyAccountController
    let track: Track?
    var compact = false

    private var uri: String? { track?.spotifyURI }
    private var isCurrentItem: Bool { uri != nil && account.libraryItemURI == uri }
    private var isSaved: Bool { isCurrentItem && account.libraryItemState == .saved }
    private var isLoading: Bool { isCurrentItem && account.libraryItemState == .loading }
    private var canToggle: Bool {
        account.isConnected
            && isCurrentItem
            && !account.isLibraryUpdating
            && (
                account.libraryItemState == .saved
                    || account.libraryItemState == .notSaved
                    || account.libraryItemState == .failed
            )
    }

    var body: some View {
        Button {
            guard let uri else { return }
            Task {
                if account.libraryItemState == .failed {
                    await account.refreshSavedState(for: uri, force: true)
                } else {
                    await account.toggleSavedState(for: uri)
                }
            }
        } label: {
            ZStack {
                Image(systemName: isSaved ? "heart.fill" : "heart")
                    .font(.system(size: compact ? 11 : 12, weight: .semibold))
                    .foregroundStyle(isSaved ? MenuMusicStyle.accent : Color.secondary)
                    .opacity(isLoading ? 0 : 1)

                if isLoading {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
            .frame(width: compact ? 22 : 26, height: compact ? 22 : 26)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canToggle)
        .help(helpText)
        .accessibilityLabel(L10n.string(isSaved ? "Remove from Your Library" : "Save to Your Library"))
        .accessibilityValue(L10n.string(isSaved ? "Saved" : "Not saved"))
        .task(id: "\(uri ?? "")|\(account.isConnected)") {
            await account.refreshSavedState(for: uri)
        }
    }

    private var helpText: String {
        if !account.isConnected {
            return L10n.string("Connect Spotify in Settings to use Like")
        }
        if let error = account.libraryErrorMessage, isCurrentItem {
            return error
        }
        return L10n.string(isSaved ? "Remove from Your Library" : "Save to Your Library")
    }
}
