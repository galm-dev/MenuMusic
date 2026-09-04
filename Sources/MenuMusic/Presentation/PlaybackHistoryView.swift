import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PlaybackHistoryView: View {
    // The list is rebuilt and refiltered on every change this view observes, so
    // it observes the history only; playback feedback is observed one level down.
    let store: PlaybackStore
    @ObservedObject private var history: PlaybackHistoryStore

    @State private var query = ""
    @State private var range = HistoryRange.all
    @State private var exportFeedback: String?

    init(store: PlaybackStore) {
        self.store = store
        _history = ObservedObject(wrappedValue: store.history)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if filteredEntries.isEmpty {
                ContentUnavailableView {
                    Label(L10n.string(emptyTitle), systemImage: query.isEmpty ? "clock.arrow.circlepath" : "magnifyingglass")
                } description: {
                    Text(L10n.string(emptyDetail))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(filteredEntries) { entry in
                    historyRow(entry)
                }
                .listStyle(.inset)
            }

            if let error = history.persistenceError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.orange.opacity(0.08))
            }
        }
        .frame(minWidth: 520, minHeight: 500)
        .background(MenuMusicSurface())
        .overlay(alignment: .topTrailing) {
            HistoryFeedbackOverlay(store: store, exportFeedback: exportFeedback)
        }
    }

    private var header: some View {
        VStack(spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Playback History")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Stored only on this Mac")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Export", systemImage: "square.and.arrow.up") { exportHistory() }
                    .disabled(history.entries.isEmpty)
                    .keyboardShortcut("e", modifiers: .command)
            }

            HStack(spacing: 10) {
                TextField("Search songs, artists, or albums", text: $query)
                    .textFieldStyle(.roundedBorder)
                Picker("Period", selection: $range) {
                    ForEach(HistoryRange.allCases) { range in
                        Text(range.label).tag(range)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 190)
            }
        }
        .padding(16)
    }

    private func historyRow(_ entry: PlaybackHistoryEntry) -> some View {
        HStack(spacing: 12) {
            ArtworkView(url: entry.track.artworkURL, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.track.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                Text(entry.track.artist)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(entry.track.album)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text(entry.playedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
            TrackActionsMenu(store: store, track: entry.track, compact: true)
        }
        .padding(.vertical, 4)
        .contextMenu {
            Button("Open Track in Spotify") { store.openTrack(entry.track) }
                .disabled(entry.track.preferredSpotifyURL == nil)
            Divider()
            ForEach(TrackCopyField.allCases) { field in
                Button(field.label) { store.copyTrack(entry.track, field: field) }
                    .disabled(field.value(for: entry.track) == nil)
            }
        }
    }

    private var filteredEntries: [PlaybackHistoryEntry] {
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let cutoff = range.cutoff(from: Date())
        return history.entries.filter { entry in
            guard cutoff.map({ entry.playedAt >= $0 }) ?? true else { return false }
            guard !trimmedQuery.isEmpty else { return true }
            let searchableText = [entry.track.title, entry.track.artist, entry.track.album]
                .joined(separator: " ")
            return searchableText.localizedCaseInsensitiveContains(trimmedQuery)
        }
    }

    private var emptyTitle: String {
        query.isEmpty ? "No playback history yet" : "No matching tracks"
    }

    private var emptyDetail: String {
        query.isEmpty
            ? "Tracks appear here when Spotify starts playing them."
            : "Try another search or period."
    }

    private func exportHistory() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = L10n.string("MenuMusic Playback History.json")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try history.exportData().write(to: url, options: .atomic)
            showExportFeedback(L10n.string("History exported"))
        } catch {
            showExportFeedback(L10n.string("Export failed"))
        }
    }

    private func showExportFeedback(_ message: String) {
        exportFeedback = message
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            exportFeedback = nil
        }
    }
}

private struct HistoryFeedbackOverlay: View {
    @ObservedObject var store: PlaybackStore
    let exportFeedback: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let feedback = store.trackActionFeedback ?? exportFeedback {
                TrackActionFeedbackView(message: feedback)
                    .padding(12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: store.trackActionFeedback)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: exportFeedback)
    }
}

private enum HistoryRange: String, CaseIterable, Identifiable {
    case all
    case today
    case week

    var id: Self { self }

    var label: String {
        switch self {
        case .all: L10n.string("All")
        case .today: L10n.string("Today")
        case .week: L10n.string("7 Days")
        }
    }

    func cutoff(from date: Date) -> Date? {
        switch self {
        case .all:
            nil
        case .today:
            Calendar.current.startOfDay(for: date)
        case .week:
            Calendar.current.date(byAdding: .day, value: -7, to: date)
        }
    }
}
