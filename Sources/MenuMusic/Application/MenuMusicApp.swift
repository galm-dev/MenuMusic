import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store: PlaybackStore
    let diagnostics: AppDiagnosticsController
    let localAutomation: LocalAutomationController
    let spotifyAccount: SpotifyAccountController
    private var statusBarCoordinator: StatusBarCoordinator?

    #if UI_TEST_HOST
    private var uiTestWindowController: NSWindowController?
    private var uiTestAuxiliaryWindowController: NSWindowController?
    #endif

    override init() {
        #if !UI_TEST_HOST
        LegacyPreferencesMigrator.migrateIfNeeded()
        #endif
        diagnostics = AppDiagnosticsController()
        #if UI_TEST_HOST
        spotifyAccount = SpotifyAccountController(
            defaults: UserDefaults(suiteName: "MenuMusicSpotifyUITest.\(UUID().uuidString)")!,
            credentialStore: InMemorySpotifyCredentialStore()
        )
        let processInfo = ProcessInfo.processInfo
        if let historyPath = processInfo.environment["MENUMUSIC_UI_TEST_HISTORY_FILE"] {
            store = PlaybackStore(
                history: PlaybackHistoryStore(fileURL: URL(fileURLWithPath: historyPath))
            )
        } else if processInfo.arguments.contains("--ui-test") {
            let historyURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("MenuMusicUITest-\(UUID().uuidString)", isDirectory: true)
                .appendingPathComponent("history.json")
            store = PlaybackStore(history: PlaybackHistoryStore(fileURL: historyURL))
        } else {
            store = PlaybackStore()
        }
        #else
        spotifyAccount = SpotifyAccountController()
        store = PlaybackStore()
        #endif
        #if UI_TEST_HOST
        localAutomation = LocalAutomationController(
            store: store,
            defaults: UserDefaults(suiteName: "MenuMusicAutomationUITest.\(UUID().uuidString)")!,
            runsScheduler: false
        )
        #else
        localAutomation = LocalAutomationController(store: store)
        #endif
        super.init()
        MenuMusicIntentBridge.shared.configure(store: store, localAutomation: localAutomation)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let isUITestHost = ProcessInfo.processInfo.arguments.contains("--ui-test")
        let showsSettings = ProcessInfo.processInfo.arguments.contains("--show-settings")
        let showsPlayer = ProcessInfo.processInfo.arguments.contains("--show-player")
        let showsMiniPlayer = ProcessInfo.processInfo.arguments.contains("--show-mini-player")
        NSApplication.shared.setActivationPolicy(
            isUITestHost || showsSettings || showsPlayer || showsMiniPlayer ? .regular : .accessory
        )
        let statusBarCoordinator = StatusBarCoordinator(
            store: store,
            diagnostics: diagnostics,
            localAutomation: localAutomation,
            spotifyAccount: spotifyAccount
        )
        self.statusBarCoordinator = statusBarCoordinator
        MenuMusicIntentBridge.shared.configurePresentation(
            presentPlayer: { [weak statusBarCoordinator] in statusBarCoordinator?.presentPlayer() },
            presentMiniPlayer: { [weak statusBarCoordinator] in statusBarCoordinator?.presentMiniPlayer() }
        )
        store.start()
        localAutomation.start()
        if showsSettings {
            NSApplication.shared.activate(ignoringOtherApps: true)
            statusBarCoordinator.presentSettings()
        } else if showsPlayer {
            NSApplication.shared.activate(ignoringOtherApps: true)
            statusBarCoordinator.presentPlayer()
        } else if showsMiniPlayer {
            NSApplication.shared.activate(ignoringOtherApps: true)
            statusBarCoordinator.presentMiniPlayer()
        }
        if isUITestHost {
            NSApplication.shared.activate(ignoringOtherApps: true)
            #if UI_TEST_HOST
            let showsMiniPlayer = ProcessInfo.processInfo.arguments.contains("--ui-test-mini")
            let showsExpandedMiniPlayer = ProcessInfo.processInfo.arguments.contains("--ui-test-mini-expanded")
            let showsHistory = ProcessInfo.processInfo.arguments.contains("--ui-test-history")
            let showsSettings = ProcessInfo.processInfo.arguments.contains("--ui-test-settings")
            if showsMiniPlayer {
                let testDefaults = UserDefaults(suiteName: "MenuMusicMiniPlayerUITest.\(UUID().uuidString)")!
                let presentation = MiniPlayerPresentationState(
                    defaults: testDefaults,
                    initialExpanded: showsExpandedMiniPlayer,
                    initialPinned: false,
                    persistsChanges: false
                )
                let historyController = PlaybackHistoryWindowController(store: store)
                let controller = MiniPlayerWindowController(
                    store: store,
                    spotifyAccount: spotifyAccount,
                    presentation: presentation,
                    frameAutosaveName: "",
                    showHistory: { [weak historyController] in historyController?.show() }
                )
                uiTestWindowController = controller
                uiTestAuxiliaryWindowController = historyController
                controller.toggle()
                return
            }

            let contentSize = if showsHistory {
                NSSize(width: 560, height: 560)
            } else if showsSettings {
                NSSize(width: 580, height: 680)
            } else {
                NSSize(width: 360, height: 500)
            }
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: contentSize),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            let windowTitle = if showsHistory {
                "MenuMusic History UI Test"
            } else if showsSettings {
                "MenuMusic Settings UI Test"
            } else {
                "MenuMusic UI Test"
            }
            window.title = windowTitle
            let rootView = if showsHistory {
                AnyView(PlaybackHistoryView(store: store))
            } else if showsSettings {
                AnyView(
                    SettingsView(
                        store: store,
                        diagnostics: diagnostics,
                        launchAtLogin: LaunchAtLoginController(service: UITestLaunchAtLoginService()),
                        localAutomation: localAutomation,
                        spotifyAccount: spotifyAccount
                    )
                )
            } else {
                AnyView(PlaybackPopoverView(store: store, spotifyAccount: spotifyAccount))
            }
            let hostingController = NSHostingController(rootView: rootView)
            hostingController.sizingOptions = []
            window.contentViewController = hostingController
            window.setContentSize(contentSize)
            window.center()
            let controller = NSWindowController(window: window)
            uiTestWindowController = controller
            controller.showWindow(nil)
            #endif
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            Task { await spotifyAccount.handleCallback(url) }
        }
    }
}

#if UI_TEST_HOST
@MainActor
private final class UITestLaunchAtLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus = .disabled

    func setEnabled(_ enabled: Bool) {
        status = enabled ? .enabled : .disabled
    }

    func openSettings() {}
}

private final class InMemorySpotifyCredentialStore: SpotifyCredentialStoring, @unchecked Sendable {
    private var credential: SpotifyOAuthCredential?

    func load() -> SpotifyOAuthCredential? { credential }
    func save(_ credential: SpotifyOAuthCredential) { self.credential = credential }
    func delete() { credential = nil }
}
#endif

@main
struct MenuMusicApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            SettingsView(
                store: appDelegate.store,
                diagnostics: appDelegate.diagnostics,
                localAutomation: appDelegate.localAutomation,
                spotifyAccount: appDelegate.spotifyAccount
            )
        }
    }
}
