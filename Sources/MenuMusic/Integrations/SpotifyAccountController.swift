@preconcurrency import AppKit
import Combine
import CryptoKit
import Foundation
import Security

enum SpotifyAccountState: Sendable, Equatable {
    case notConfigured
    case disconnected
    case authorizing
    case connected
}

enum SpotifyLibraryItemState: Sendable, Equatable {
    case unavailable
    case loading
    case notSaved
    case saved
    case failed
}

struct SpotifyOAuthCredential: Codable, Sendable, Equatable {
    var accessToken: String
    var refreshToken: String
    var expiresAt: Date
    var scope: String
}

enum SpotifyAccountError: LocalizedError, Sendable, Equatable {
    case missingClientID
    case invalidAuthorizationResponse
    case stateMismatch
    case authorizationDenied(String)
    case tokenExchangeFailed(Int)
    case missingRefreshToken
    case keychainFailure(OSStatus)
    case libraryRequestFailed(Int)
    case malformedLibraryResponse

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            L10n.string("Enter a Spotify Client ID first.")
        case .invalidAuthorizationResponse:
            L10n.string("Spotify returned an invalid authorization response.")
        case .stateMismatch:
            L10n.string("Spotify authorization could not be verified. Try connecting again.")
        case let .authorizationDenied(message):
            message
        case .tokenExchangeFailed:
            L10n.string("Spotify sign-in could not be completed.")
        case .missingRefreshToken:
            L10n.string("Connect Spotify again to continue.")
        case .keychainFailure:
            L10n.string("MenuMusic could not access its Spotify credential in Keychain.")
        case .libraryRequestFailed:
            L10n.string("Spotify could not update Your Library.")
        case .malformedLibraryResponse:
            L10n.string("Spotify returned an invalid library response.")
        }
    }
}

protocol SpotifyCredentialStoring: Sendable {
    func load() throws -> SpotifyOAuthCredential?
    func save(_ credential: SpotifyOAuthCredential) throws
    func delete() throws
}

struct SpotifyKeychainCredentialStore: SpotifyCredentialStoring {
    private let service = "dev.marcusmartins.MenuMusic.MVP.spotify.oauth"
    private let account = "spotify-account"

    func load() throws -> SpotifyOAuthCredential? {
        var query = baseQuery
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else {
            throw SpotifyAccountError.keychainFailure(status)
        }
        return try JSONDecoder().decode(SpotifyOAuthCredential.self, from: data)
    }

    func save(_ credential: SpotifyOAuthCredential) throws {
        let data = try JSONEncoder().encode(credential)
        let attributes = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(baseQuery as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        guard updateStatus == errSecItemNotFound else {
            throw SpotifyAccountError.keychainFailure(updateStatus)
        }

        var query = baseQuery
        query[kSecValueData as String] = data
        let addStatus = SecItemAdd(query as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw SpotifyAccountError.keychainFailure(addStatus)
        }
    }

    func delete() throws {
        let status = SecItemDelete(baseQuery as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SpotifyAccountError.keychainFailure(status)
        }
    }

    private var baseQuery: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
    }
}

protocol SpotifyHTTPTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

struct SpotifyURLSessionTransport: SpotifyHTTPTransport {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw SpotifyAccountError.invalidAuthorizationResponse
        }
        return (data, response)
    }
}

@MainActor
final class SpotifyAccountController: ObservableObject {
    static let redirectURI = "menumusic://spotify-callback"
    static let requestedScopes = ["user-library-read", "user-library-modify"]

    @Published private(set) var state: SpotifyAccountState
    @Published private(set) var errorMessage: String?
    @Published private(set) var clientID: String
    @Published private(set) var libraryItemURI: String?
    @Published private(set) var libraryItemState: SpotifyLibraryItemState = .unavailable
    @Published private(set) var libraryErrorMessage: String?
    @Published private(set) var isLibraryUpdating = false

    private let defaults: UserDefaults
    private let credentialStore: any SpotifyCredentialStoring
    private let transport: any SpotifyHTTPTransport
    private let openURL: (URL) -> Bool
    private var pendingAuthorization: PendingAuthorization?
    private var lastLibraryRefreshAt: Date?

    init(
        defaults: UserDefaults = .standard,
        credentialStore: any SpotifyCredentialStoring = SpotifyKeychainCredentialStore(),
        transport: any SpotifyHTTPTransport = SpotifyURLSessionTransport(),
        openURL: @escaping (URL) -> Bool = { NSWorkspace.shared.open($0) }
    ) {
        self.defaults = defaults
        self.credentialStore = credentialStore
        self.transport = transport
        self.openURL = openURL
        let storedClientID = defaults.string(forKey: Keys.clientID) ?? ""
        clientID = storedClientID
        libraryItemURI = nil
        pendingAuthorization = Self.loadPendingAuthorization(
            from: defaults,
            clientID: storedClientID
        )
        if storedClientID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            state = .notConfigured
        } else if (try? credentialStore.load()) != nil {
            state = .connected
        } else if pendingAuthorization != nil {
            state = .authorizing
        } else {
            state = .disconnected
        }
    }

    var isConnected: Bool { state == .connected }

    func updateClientID(_ value: String) {
        let normalized = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalized != clientID else { return }
        clientID = normalized
        defaults.set(normalized, forKey: Keys.clientID)
        clearPendingAuthorization()
        do {
            try credentialStore.delete()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        state = normalized.isEmpty ? .notConfigured : .disconnected
        resetLibraryState()
    }

    func connect() {
        do {
            let url = try beginAuthorizationURL()
            guard openURL(url) else {
                throw SpotifyAccountError.invalidAuthorizationResponse
            }
        } catch {
            state = clientID.isEmpty ? .notConfigured : .disconnected
            errorMessage = error.localizedDescription
        }
    }

    func beginAuthorizationURL(
        verifier: String = SpotifyPKCE.makeVerifier(),
        state authorizationState: String = UUID().uuidString
    ) throws -> URL {
        let normalizedClientID = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedClientID.isEmpty else { throw SpotifyAccountError.missingClientID }
        let challenge = SpotifyPKCE.challenge(for: verifier)
        var components = URLComponents(string: "https://accounts.spotify.com/authorize")!
        components.queryItems = [
            URLQueryItem(name: "client_id", value: normalizedClientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: Self.requestedScopes.joined(separator: " ")),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "state", value: authorizationState),
        ]
        guard let url = components.url else { throw SpotifyAccountError.invalidAuthorizationResponse }
        let authorization = PendingAuthorization(
            verifier: verifier,
            state: authorizationState,
            clientID: normalizedClientID,
            createdAt: Date()
        )
        pendingAuthorization = authorization
        defaults.set(try? JSONEncoder().encode(authorization), forKey: Keys.pendingAuthorization)
        state = .authorizing
        errorMessage = nil
        return url
    }

    func handleCallback(_ url: URL) async {
        guard url.scheme == "menumusic", url.host == "spotify-callback" else { return }
        do {
            guard let pendingAuthorization else {
                if isConnected { return }
                throw SpotifyAccountError.invalidAuthorizationResponse
            }
            guard pendingAuthorization.isValid(for: clientID) else {
                throw SpotifyAccountError.invalidAuthorizationResponse
            }
            let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let values = Dictionary(uniqueKeysWithValues: (components?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
            if let error = values["error"], !error.isEmpty {
                throw SpotifyAccountError.authorizationDenied(error)
            }
            guard values["state"] == pendingAuthorization.state else {
                throw SpotifyAccountError.stateMismatch
            }
            guard let code = values["code"], !code.isEmpty else {
                throw SpotifyAccountError.invalidAuthorizationResponse
            }
            clearPendingAuthorization()
            let credential = try await exchangeCode(code, verifier: pendingAuthorization.verifier)
            try credentialStore.save(credential)
            state = .connected
            errorMessage = nil
            if let libraryItemURI {
                await refreshSavedState(for: libraryItemURI, force: true)
            }
        } catch {
            clearPendingAuthorization()
            state = clientID.isEmpty ? .notConfigured : .disconnected
            errorMessage = error.localizedDescription
        }
    }

    func disconnect() {
        clearPendingAuthorization()
        do {
            try credentialStore.delete()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        state = clientID.isEmpty ? .notConfigured : .disconnected
        resetLibraryState()
    }

    func refreshSavedState(for uri: String?, force: Bool = false) async {
        guard isConnected, let uri, SpotifyItemReference(rawValue: uri) != nil else {
            resetLibraryState(uri: uri)
            return
        }
        if !force,
           libraryItemURI == uri,
           libraryItemState == .saved || libraryItemState == .notSaved,
           let lastLibraryRefreshAt,
           Date().timeIntervalSince(lastLibraryRefreshAt) < 15 {
            return
        }
        guard !isLibraryUpdating else { return }

        libraryItemURI = uri
        libraryItemState = .loading
        libraryErrorMessage = nil
        do {
            let token = try await validAccessToken()
            var components = URLComponents(string: "https://api.spotify.com/v1/me/library/contains")!
            components.queryItems = [URLQueryItem(name: "uris", value: uri)]
            guard let url = components.url else { throw SpotifyAccountError.malformedLibraryResponse }
            var request = URLRequest(url: url)
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await transport.data(for: request)
            guard (200..<300).contains(response.statusCode) else {
                throw SpotifyAccountError.libraryRequestFailed(response.statusCode)
            }
            guard let saved = try JSONDecoder().decode([Bool].self, from: data).first else {
                throw SpotifyAccountError.malformedLibraryResponse
            }
            guard libraryItemURI == uri else { return }
            libraryItemState = saved ? .saved : .notSaved
            lastLibraryRefreshAt = Date()
        } catch {
            guard libraryItemURI == uri else { return }
            libraryItemState = .failed
            libraryErrorMessage = error.localizedDescription
        }
    }

    func toggleSavedState(for uri: String) async {
        guard isConnected,
              libraryItemURI == uri,
              !isLibraryUpdating,
              libraryItemState == .saved || libraryItemState == .notSaved else { return }

        let previousState = libraryItemState
        let willSave = previousState == .notSaved
        libraryItemState = willSave ? .saved : .notSaved
        libraryErrorMessage = nil
        isLibraryUpdating = true
        defer { isLibraryUpdating = false }

        do {
            let token = try await validAccessToken()
            var components = URLComponents(string: "https://api.spotify.com/v1/me/library")!
            components.queryItems = [URLQueryItem(name: "uris", value: uri)]
            guard let url = components.url else { throw SpotifyAccountError.malformedLibraryResponse }
            var request = URLRequest(url: url)
            request.httpMethod = willSave ? "PUT" : "DELETE"
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            let (_, response) = try await transport.data(for: request)
            guard (200..<300).contains(response.statusCode) else {
                throw SpotifyAccountError.libraryRequestFailed(response.statusCode)
            }
            lastLibraryRefreshAt = Date()
        } catch {
            guard libraryItemURI == uri else { return }
            libraryItemState = previousState
            libraryErrorMessage = error.localizedDescription
        }
    }

    private func resetLibraryState(uri: String? = nil) {
        libraryItemURI = uri
        libraryItemState = .unavailable
        libraryErrorMessage = nil
        isLibraryUpdating = false
        lastLibraryRefreshAt = nil
    }

    func validAccessToken() async throws -> String {
        guard var credential = try credentialStore.load() else {
            throw SpotifyAccountError.missingRefreshToken
        }
        if credential.expiresAt.timeIntervalSinceNow > 60 {
            return credential.accessToken
        }
        guard !credential.refreshToken.isEmpty else {
            throw SpotifyAccountError.missingRefreshToken
        }
        credential = try await refresh(credential)
        try credentialStore.save(credential)
        state = .connected
        return credential.accessToken
    }

    private func exchangeCode(_ code: String, verifier: String) async throws -> SpotifyOAuthCredential {
        let response = try await requestToken([
            "client_id": clientID,
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": Self.redirectURI,
            "code_verifier": verifier,
        ])
        guard let refreshToken = response.refreshToken, !refreshToken.isEmpty else {
            throw SpotifyAccountError.missingRefreshToken
        }
        return response.credential(
            refreshToken: refreshToken,
            fallbackScope: Self.requestedScopes.joined(separator: " ")
        )
    }

    private func refresh(_ credential: SpotifyOAuthCredential) async throws -> SpotifyOAuthCredential {
        let response = try await requestToken([
            "client_id": clientID,
            "grant_type": "refresh_token",
            "refresh_token": credential.refreshToken,
        ])
        return response.credential(
            refreshToken: response.refreshToken ?? credential.refreshToken,
            fallbackScope: credential.scope
        )
    }

    private func requestToken(_ fields: [String: String]) async throws -> TokenResponse {
        var request = URLRequest(url: URL(string: "https://accounts.spotify.com/api/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var body = URLComponents()
        body.queryItems = fields.sorted(by: { $0.key < $1.key }).map(URLQueryItem.init(name:value:))
        request.httpBody = body.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await transport.data(for: request)
        guard (200..<300).contains(response.statusCode) else {
            throw SpotifyAccountError.tokenExchangeFailed(response.statusCode)
        }
        return try JSONDecoder().decode(TokenResponse.self, from: data)
    }

    private func clearPendingAuthorization() {
        pendingAuthorization = nil
        defaults.removeObject(forKey: Keys.pendingAuthorization)
    }

    private static func loadPendingAuthorization(
        from defaults: UserDefaults,
        clientID: String
    ) -> PendingAuthorization? {
        guard let data = defaults.data(forKey: Keys.pendingAuthorization),
              let authorization = try? JSONDecoder().decode(PendingAuthorization.self, from: data),
              authorization.isValid(for: clientID) else {
            defaults.removeObject(forKey: Keys.pendingAuthorization)
            return nil
        }
        return authorization
    }

    private struct PendingAuthorization: Codable {
        static let lifetime: TimeInterval = 10 * 60

        let verifier: String
        let state: String
        let clientID: String
        let createdAt: Date

        func isValid(for clientID: String, now: Date = Date()) -> Bool {
            self.clientID == clientID &&
                now.timeIntervalSince(createdAt) >= 0 &&
                now.timeIntervalSince(createdAt) <= Self.lifetime
        }
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let tokenType: String
        let scope: String?
        let expiresIn: TimeInterval
        let refreshToken: String?

        enum CodingKeys: String, CodingKey {
            case accessToken = "access_token"
            case tokenType = "token_type"
            case scope
            case expiresIn = "expires_in"
            case refreshToken = "refresh_token"
        }

        func credential(refreshToken: String, fallbackScope: String) -> SpotifyOAuthCredential {
            SpotifyOAuthCredential(
                accessToken: accessToken,
                refreshToken: refreshToken,
                expiresAt: Date().addingTimeInterval(expiresIn),
                scope: scope ?? fallbackScope
            )
        }
    }

    private enum Keys {
        static let clientID = "spotifyWebAPIClientID"
        static let pendingAuthorization = "spotifyPendingAuthorization"
    }
}

enum SpotifyPKCE {
    static func makeVerifier(length: Int = 64) -> String {
        let alphabet = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
        return String((0..<length).map { _ in alphabet.randomElement()! })
    }

    static func challenge(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return Data(digest)
            .base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
