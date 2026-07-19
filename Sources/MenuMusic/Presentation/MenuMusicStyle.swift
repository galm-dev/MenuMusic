import AppKit
import SwiftUI

enum MenuMusicStyle {
    static let popoverWidth: CGFloat = 360
    static let contentInset: CGFloat = 16
    static let artworkSize: CGFloat = 84
    static let artworkRadius: CGFloat = 9
    static let accent = Color(
        nsColor: NSColor(name: "MenuMusicAccent") { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark
                ? NSColor(srgbRed: 0.34, green: 0.76, blue: 0.55, alpha: 1)
                : NSColor(srgbRed: 0.05, green: 0.45, blue: 0.27, alpha: 1)
        }
    )
}

struct MenuMusicSurface: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
            } else {
                Rectangle().fill(.regularMaterial)
            }

            LinearGradient(
                colors: colorScheme == .dark
                    ? [Color.white.opacity(0.045), Color.black.opacity(0.055)]
                    : [Color.white.opacity(0.28), Color.black.opacity(0.025)],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [MenuMusicStyle.accent.opacity(colorScheme == .dark ? 0.10 : 0.065), .clear],
                center: UnitPoint(x: 0.25, y: 0.02),
                startRadius: 0,
                endRadius: 210
            )
        }
        .allowsHitTesting(false)
    }
}

struct QuietDivider: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.08))
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}

struct HoverIconButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 28
    var action: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .frame(width: size, height: size)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.primary.opacity(isHovering ? 0.08 : 0))
        }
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
}
