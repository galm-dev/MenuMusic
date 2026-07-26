# MenuMusic

A small native macOS menu bar controller for Spotify. MenuMusic is built with Swift 6, SwiftUI, AppKit, Apple Events, Core Audio, and an optional Spotify Web API connection. It has no backend, analytics, or private API.

## Current MVP slice

- menu bar popover with track, artist, album, artwork, progress, and seek;
- play/pause, previous, and next;
- track actions to open the current item in Spotify or copy its title, artist, album, combined credit, and Spotify link;
- private local playback history with timestamps, search, period filters, track actions, and JSON export;
- direct menu bar controls: middle click or a two-finger inward pinch toggles playback, button 4 goes back, button 5 skips forward, vertical mouse or trackpad scrolling adjusts Spotify volume by 1% per line, and a horizontal two-finger swipe goes to the previous or next track;
- compact Spotify volume HUD anchored below the menu bar item while scrolling;
- clearly separated Spotify and Mac output volumes;
- explicit Spotify Automation onboarding;
- floating mini player with compact/expanded modes, always-on-top pinning, remembered position/size, keyboard controls, sharing, and history access;
- native Launch at Login control with approval status in Settings;
- setup diagnostics for Spotify availability, Automation, menu bar visibility, mouse/trackpad controls, app version, and a privacy-safe copyable report;
- English and Brazilian Portuguese UI, VoiceOver metadata, keyboard paths, adaptive contrast, and Reduce Motion support;
- native Shortcuts actions for play/pause, previous/next, Spotify volume, opening either player, and copying the current track;
- opt-in quiet hours that pause Spotify or lower only its volume, restore the prior state conservatively, and can also be started or ended from Shortcuts;
- optional Spotify OAuth 2.0 PKCE connection with Keychain-backed tokens and a real heart control for saving or removing the current track from Your Library;
- adaptive polling and optimistic play/pause feedback;
- empty, permission, and transient-error states.

The notch surface and Apple Music integration are intentionally excluded until the Spotify-first core is proven. Global keyboard shortcuts, configurable status items, and release automation remain before `1.0.0`.

## Shortcuts

After MenuMusic is installed, its native actions are available in Apple's Shortcuts app under **MenuMusic**. Playback and volume actions require Spotify Desktop to be running and the Automation permission to have been granted once in MenuMusic. Opening the player or mini player does not require Spotify.

The **Start MenuMusic Quiet Mode** and **End MenuMusic Quiet Mode** actions apply the behavior selected in MenuMusic Settings. Quiet mode restores playback or volume only when Spotify still matches the state MenuMusic applied, so a current state that was changed manually wins. The daily schedule runs entirely on the Mac and supports overnight ranges. A native macOS Focus Filter is intentionally not advertised yet: reliable background Focus execution requires a dedicated App Intents extension and shared app state, which this standalone SwiftPM bundle does not currently ship.

macOS requires an app signature with a Team ID to execute App Intents. The default ad hoc development build exposes the action catalog but can't execute those actions. After Xcode has created an Apple Development identity, install an executable Shortcuts build with:

```sh
MENUMUSIC_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./scripts/install-app.sh
```

## Requirements

- macOS 15 or newer;
- Swift 6 toolchain (Xcode 16+ or current Command Line Tools);
- Spotify Desktop for live playback control.

## Spotify account and Like

Playback control remains local and does not require a Spotify account connection in MenuMusic. The heart button is optional and uses Spotify OAuth 2.0 with PKCE and only the `user-library-read` and `user-library-modify` scopes.

Until a production Spotify application is configured for distribution, enter a Spotify Web API Client ID in MenuMusic Settings and register `menumusic://spotify-callback` as its redirect URI. The Client ID stays in local preferences, the short-lived pending PKCE session expires after ten minutes, and access and refresh tokens are stored in the macOS Keychain.

## Build and run

```sh
./scripts/install-app.sh
```

This creates a release build, installs it at `~/Applications/MenuMusic.app`, verifies its signature, and launches it. Keeping the launched app at a stable installed path avoids macOS treating transient development artifacts as different menu bar applications.

The standalone SwiftPM build also packages the checked-in `Metadata.appintents` fallback required by macOS Shortcuts. The build verifies that every declared action still has a matching runtime type in the executable, preventing a renamed intent from silently disappearing from Shortcuts when Xcode's metadata extractor is unavailable. Set `MENUMUSIC_CODESIGN_IDENTITY` to use a Team ID-bearing identity instead of the default ad hoc signature.

To build without installing:

```sh
./scripts/build-app.sh
```

Run the automated suite with `swift test` when Xcode 16+ is installed and selected. A standalone Command Line Tools installation can build the app, but some distributions do not include the `Testing` runtime.

For visual automation, build the debug-only window host and launch it directly:

```sh
UI_TEST_HOST=1 ./scripts/build-app.sh debug
./dist/MenuMusic.app/Contents/MacOS/MenuMusic --ui-test
```

Use `--ui-test --ui-test-mini` to host the compact mini player, add `--ui-test-mini-expanded` for its expanded mode, use `--ui-test --ui-test-history` for playback history, or `--ui-test --ui-test-settings` for Settings.
Set `MENUMUSIC_UI_TEST_HISTORY_FILE` to load an isolated history fixture in the visual host.
Append `-AppleLanguages '(pt-BR)' -AppleLocale pt_BR` to smoke the Brazilian Portuguese localization without changing the Mac language.

`UI_TEST_HOST` is compile-time-only and is absent from normal debug and release bundles.

The first connection is initiated only after clicking **Request Access**. macOS then asks whether MenuMusic may automate Spotify.

## Architecture

`PlaybackProvider` isolates Spotify's AppleScript dictionary from the UI. `PlaybackStore` is the single observable state shared by the menu popover and mini player. `SystemAudioService` uses public Core Audio properties and reports unsupported output-device volume without simulating media keys or installing a driver.

## Privacy

MenuMusic stores preferences and playback history locally and performs no telemetry. History can be exported explicitly from its window. Artwork may be downloaded from the HTTPS URL Spotify exposes. When the optional account connection is enabled, MenuMusic contacts Spotify Accounts to exchange or refresh OAuth tokens and Spotify Web API to read or change the saved state of the current track. It does not upload playback history.

## License

MIT. See [LICENSE](LICENSE).
