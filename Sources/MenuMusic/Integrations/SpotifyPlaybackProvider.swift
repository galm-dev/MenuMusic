@preconcurrency import AppKit
import Foundation

actor SpotifyPlaybackProvider: PlaybackProvider {
    private let bundleIdentifier = "com.spotify.client"
    private var compiledScripts: [String: NSAppleScript] = [:]
    private var knownInstalled = false

    func availability() -> PlayerAvailability {
        if !knownInstalled {
            guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) != nil else {
                return .notInstalled
            }
            knownInstalled = true
        }
        return NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
            ? .notRunning
            : .running
    }

    func snapshot() throws -> PlaybackSnapshot {
        guard availability() == .running else { throw PlaybackProviderError.notRunning }

        let result = try execute("""
            tell application id "com.spotify.client"
                set playbackState to player state as string
                if playbackState is "stopped" then
                    return {playbackState, "", "", "", 0, 0, sound volume, "", ""}
                end if
                set currentItem to current track
                set spotifyReference to ""
                try
                    set spotifyReference to spotify url of currentItem
                end try
                return {playbackState, name of currentItem, artist of currentItem, album of currentItem, duration of currentItem, player position, sound volume, artwork url of currentItem, spotifyReference}
            end tell
            """)

        guard result.numberOfItems >= 9 else { throw PlaybackProviderError.malformedResponse }
        let state = string(at: 1, in: result)
        if state == "stopped" { return .idle }

        // Spotify's AppleScript dictionary reports track duration in milliseconds,
        // while player position is expressed in seconds.
        let duration = number(at: 5, in: result) / 1_000
        let spotifyReference = SpotifyItemReference(rawValue: string(at: 9, in: result))
        let track = Track(
            title: string(at: 2, in: result),
            artist: string(at: 3, in: result),
            album: string(at: 4, in: result),
            duration: duration,
            artworkURL: URL(string: string(at: 8, in: result)).flatMap { $0.scheme == "https" ? $0 : nil },
            spotifyURI: spotifyReference?.uri,
            spotifyURL: spotifyReference?.webURL
        )

        return PlaybackSnapshot(
            phase: state == "playing" ? .playing : .paused,
            track: track,
            position: min(max(number(at: 6, in: result), 0), duration),
            playerVolume: min(max(number(at: 7, in: result) / 100, 0), 1),
            capabilities: .spotify
        )
    }

    func playPause() throws { _ = try execute("tell application id \"com.spotify.client\" to playpause") }
    func next() throws { _ = try execute("tell application id \"com.spotify.client\" to next track") }
    func previous() throws { _ = try execute("tell application id \"com.spotify.client\" to previous track") }

    func seek(to seconds: TimeInterval) throws {
        let safeValue = max(0, seconds)
        _ = try execute(
            "tell application id \"com.spotify.client\" to set player position to \(safeValue)",
            reusable: false
        )
    }

    func setVolume(_ value: Double) throws {
        let percent = Int((min(max(value, 0), 1) * 100).rounded())
        _ = try execute(
            "tell application id \"com.spotify.client\" to set sound volume to \(percent)",
            reusable: false
        )
    }

    // Compiling a script runs the XProtect malware scan over its source, which
    // costs far more than the Apple event itself. Scripts with a constant source
    // are compiled once and reused; only seek and volume interpolate a value.
    private func execute(_ source: String, reusable: Bool = true) throws -> NSAppleEventDescriptor {
        let script: NSAppleScript
        if reusable, let cached = compiledScripts[source] {
            script = cached
        } else {
            guard let compiled = NSAppleScript(source: source) else {
                throw PlaybackProviderError.malformedResponse
            }
            var compileError: NSDictionary?
            if compiled.compileAndReturnError(&compileError), reusable {
                compiledScripts[source] = compiled
            }
            script = compiled
        }

        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if let error, let number = error[NSAppleScript.errorNumber] as? Int {
            switch number {
            case -1743: throw PlaybackProviderError.permissionDenied
            case -600, -609: throw PlaybackProviderError.notRunning
            case -1712: throw PlaybackProviderError.notResponding
            default: throw PlaybackProviderError.commandFailed(number)
            }
        }
        return result
    }

    private func string(at index: Int, in descriptor: NSAppleEventDescriptor) -> String {
        descriptor.atIndex(index)?.stringValue ?? ""
    }

    private func number(at index: Int, in descriptor: NSAppleEventDescriptor) -> Double {
        guard let value = descriptor.atIndex(index) else { return 0 }
        return Self.parseNumber(value.stringValue ?? "") ?? value.doubleValue
    }

    static func parseNumber(_ value: String) -> Double? {
        if let number = Double(value) { return number }
        guard value.contains(","), !value.contains(".") else { return nil }
        return Double(value.replacingOccurrences(of: ",", with: "."))
    }
}
