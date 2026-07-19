import Foundation
import Testing
@testable import MenuMusic

@Test func spotifyPKCEChallengeMatchesRFCExample() {
    let verifier = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
    #expect(SpotifyPKCE.challenge(for: verifier) == "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
}

@Test @MainActor func spotifyAuthorizationURLUsesPKCEAndRequiredScopes() throws {
    let suiteName = "SpotifyAccountControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.set("client-id", forKey: "spotifyWebAPIClientID")
    let controller = SpotifyAccountController(defaults: defaults, credentialStore: TestSpotifyCredentialStore())

    let url = try controller.beginAuthorizationURL(verifier: "verifier", state: "expected-state")
    let values = Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.map { ($0.name, $0.value!) })

    #expect(values["client_id"] == "client-id")
    #expect(values["redirect_uri"] == SpotifyAccountController.redirectURI)
    #expect(values["code_challenge_method"] == "S256")
    #expect(values["code_challenge"] == SpotifyPKCE.challenge(for: "verifier"))
    #expect(values["scope"] == "user-library-read user-library-modify")
    #expect(values["state"] == "expected-state")
    #expect(controller.state == .authorizing)
}

@Test @MainActor func spotifyCallbackRejectsMismatchedStateWithoutNetworkCall() async throws {
    let suiteName = "SpotifyAccountControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.set("client-id", forKey: "spotifyWebAPIClientID")
    let transport = RecordingSpotifyTransport()
    let controller = SpotifyAccountController(
        defaults: defaults,
        credentialStore: TestSpotifyCredentialStore(),
        transport: transport
    )
    _ = try controller.beginAuthorizationURL(verifier: "verifier", state: "expected-state")

    await controller.handleCallback(URL(string: "menumusic://spotify-callback?code=code&state=wrong-state")!)

    #expect(controller.state == .disconnected)
    #expect(controller.errorMessage == SpotifyAccountError.stateMismatch.localizedDescription)
    #expect(await transport.requests.isEmpty)
}

@Test @MainActor func spotifyCallbackExchangesCodeAndStoresCredential() async throws {
    let suiteName = "SpotifyAccountControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.set("client-id", forKey: "spotifyWebAPIClientID")
    let credentialStore = TestSpotifyCredentialStore()
    let responseData = Data(
        #"{"access_token":"access","token_type":"Bearer","scope":"user-library-read user-library-modify","expires_in":3600,"refresh_token":"refresh"}"#.utf8
    )
    let transport = RecordingSpotifyTransport(responseData: responseData, statusCode: 200)
    let controller = SpotifyAccountController(
        defaults: defaults,
        credentialStore: credentialStore,
        transport: transport
    )
    _ = try controller.beginAuthorizationURL(verifier: "verifier", state: "expected-state")

    await controller.handleCallback(URL(string: "menumusic://spotify-callback?code=authorization-code&state=expected-state")!)

    #expect(controller.state == .connected)
    #expect(controller.errorMessage == nil)
    #expect(credentialStore.credential?.accessToken == "access")
    #expect(credentialStore.credential?.refreshToken == "refresh")
    let request = try #require(await transport.requests.first)
    #expect(request.url?.absoluteString == "https://accounts.spotify.com/api/token")
    let body = String(data: try #require(request.httpBody), encoding: .utf8)
    #expect(body?.contains("code=authorization-code") == true)
    #expect(body?.contains("code_verifier=verifier") == true)
    #expect(body?.contains("client_id=client-id") == true)
}

private final class TestSpotifyCredentialStore: SpotifyCredentialStoring, @unchecked Sendable {
    var credential: SpotifyOAuthCredential?

    func load() -> SpotifyOAuthCredential? { credential }
    func save(_ credential: SpotifyOAuthCredential) { self.credential = credential }
    func delete() { credential = nil }
}

private actor RecordingSpotifyTransport: SpotifyHTTPTransport {
    private(set) var requests: [URLRequest] = []
    private let responseData: Data
    private let statusCode: Int

    init(responseData: Data = Data(), statusCode: Int = 500) {
        self.responseData = responseData
        self.statusCode = statusCode
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        return (
            responseData,
            HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
        )
    }
}
