import SwiftUI

struct PlaybackControls: View {
    @ObservedObject var store: PlaybackStore
    var compact = false
    var enabled = true

    var body: some View {
        HStack(spacing: compact ? 14 : 20) {
            control("backward.fill", label: L10n.string("Previous track"), primary: false) { await store.previous() }
            control(
                store.phase == .playing ? "pause.fill" : "play.fill",
                label: L10n.string(store.phase == .playing ? "Pause" : "Play"),
                primary: true
            ) {
                await store.playPause()
            }
            control("forward.fill", label: L10n.string("Next track"), primary: false) { await store.next() }
        }
        .disabled(!store.isPlayerAvailable || !enabled)
    }

    private func control(
        _ symbol: String,
        label: String,
        primary: Bool,
        action: @escaping @MainActor () async -> Void
    ) -> some View {
        TransportButton(
            symbol: symbol,
            label: label,
            size: primary ? (compact ? 34 : 44) : (compact ? 28 : 32),
            primary: primary,
            action: { Task { await action() } }
        )
    }
}

private struct TransportButton: View {
    let symbol: String
    let label: String
    let size: CGFloat
    let primary: Bool
    let action: () -> Void

    @State private var isHovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: primary ? size * 0.38 : size * 0.34, weight: .semibold))
                .offset(x: primary && symbol == "play.fill" ? 1 : 0)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(foregroundColor)
        .background {
            Circle()
                .fill(backgroundColor)
                .shadow(color: primary ? .black.opacity(0.16) : .clear, radius: 4, y: 2)
        }
        .scaleEffect(isHovering && isEnabled ? 1.035 : 1)
        .onHover { hovering in
            if reduceMotion {
                isHovering = hovering
            } else {
                withAnimation(.easeOut(duration: 0.14)) { isHovering = hovering }
            }
        }
        .help(label)
        .accessibilityLabel(label)
    }

    private var foregroundColor: Color {
        guard isEnabled else { return .secondary.opacity(0.55) }
        if primary {
            return colorScheme == .dark ? Color.black.opacity(0.86) : Color.white.opacity(0.96)
        }
        return .primary
    }

    private var backgroundColor: Color {
        guard isEnabled else { return Color.primary.opacity(0.08) }
        if primary {
            return colorScheme == .dark ? Color.white.opacity(0.94) : Color.black.opacity(0.86)
        }
        return Color.primary.opacity(isHovering ? 0.08 : 0)
    }
}
