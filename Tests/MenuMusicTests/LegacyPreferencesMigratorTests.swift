import Foundation
import Testing
@testable import MenuMusic

@Test @MainActor
func migratesUsefulPreferencesWithoutCopyingStatusItemOrPermissionState() {
    let legacySuite = "LegacyPreferencesMigratorTests.legacy.\(UUID().uuidString)"
    let currentSuite = "LegacyPreferencesMigratorTests.current.\(UUID().uuidString)"
    let legacy = UserDefaults(suiteName: legacySuite)!
    let current = UserDefaults(suiteName: currentSuite)!
    defer {
        legacy.removePersistentDomain(forName: legacySuite)
        current.removePersistentDomain(forName: currentSuite)
    }

    legacy.set("test-client-id", forKey: "spotifyWebAPIClientID")
    legacy.set("system", forKey: "preferredVolumeTarget")
    legacy.set("authorized", forKey: "automationPermission")
    legacy.set(true, forKey: "NSStatusItem VisibleCC Item-0")
    current.set("spotify", forKey: "preferredVolumeTarget")

    LegacyPreferencesMigrator.migrateIfNeeded(from: legacy, to: current)

    #expect(current.string(forKey: "spotifyWebAPIClientID") == "test-client-id")
    #expect(current.string(forKey: "preferredVolumeTarget") == "spotify")
    #expect(current.object(forKey: "automationPermission") == nil)
    #expect(current.object(forKey: "NSStatusItem VisibleCC Item-0") == nil)
    #expect(current.bool(forKey: LegacyPreferencesMigrator.migrationMarker))

    legacy.set("changed-client-id", forKey: "spotifyWebAPIClientID")
    LegacyPreferencesMigrator.migrateIfNeeded(from: legacy, to: current)
    #expect(current.string(forKey: "spotifyWebAPIClientID") == "test-client-id")
}
