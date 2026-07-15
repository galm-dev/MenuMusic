import Foundation

enum DurationFormatter {
    static func string(from interval: TimeInterval) -> String {
        guard interval.isFinite,
              interval > 0,
              interval.rounded(.down) <= Double(Int.max)
        else { return "0:00" }
        let total = Int(interval.rounded(.down))
        let hours = total / 3_600
        let minutes = (total % 3_600) / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%d:%02d", minutes, seconds)
    }
}
