import Foundation

enum LegacyPreferencesMigrator {
    static let legacySuiteName = "dev.marcusmartins.MenuMusic.MVP"
    static let migrationMarker = "migration.preferencesFromMVP.v1"

    private static let migratedKeys = [
        "spotifyWebAPIClientID",
        "preferredVolumeTarget",
        "localAutomation.configuration",
        "localAutomation.shortcutActive",
        "localAutomation.restorePoint",
        "miniPlayer.isExpanded",
        "miniPlayer.isPinned",
        "miniPlayer.expandedWidth",
        "miniPlayer.expandedHeight",
    ]

    static func migrateIfNeeded(
        from legacyDefaults: UserDefaults? = UserDefaults(suiteName: legacySuiteName),
        to currentDefaults: UserDefaults = .standard
    ) {
        guard !currentDefaults.bool(forKey: migrationMarker) else { return }

        if let legacyDefaults {
            for key in migratedKeys where currentDefaults.object(forKey: key) == nil {
                guard let value = legacyDefaults.object(forKey: key) else { continue }
                currentDefaults.set(value, forKey: key)
            }
        }

        currentDefaults.set(true, forKey: migrationMarker)
    }
}
