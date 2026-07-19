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

@Test @MainActor func spotifyCallbackSurvivesAppRelaunch() async throws {
    let suiteName = "SpotifyAccountControllerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defer { defaults.removePersistentDomain(forName: suiteName) }
    defaults.set("client-id", forKey: "spotifyWebAPIClientID")
    let credentialStore = TestSpotifyCredentialStore()
    let responseData = Data(
        #"{"access_token":"access","token_type":"Bearer","scope":"user-library-read user-library-modify","expires_in":3600,"refresh_token":"refresh"}"#.utf8
    )
    let transport = RecordingSpotifyTransport(responseData: responseData, statusCode: 200)
    let authorizingController = SpotifyAccountController(
        defaults: defaults,
        credentialStore: credentialStore,
        transport: transport
    )
    _ = try authorizingController.beginAuthorizationURL(verifier: "verifier", state: "expected-state")

    let callbackController = SpotifyAccountController(
        defaults: defaults,
        credentialStore: credentialStore,
        transport: transport
    )
    #expect(callbackController.state == .authorizing)
    await callbackController.handleCallback(
        URL(string: "menumusic://spotify-callback?code=authorization-code&state=expected-state")!
    )

    #expect(callbackController.state == .connected)
    #expect(callbackController.errorMessage == nil)
    #expect(credentialStore.credential?.accessToken == "access")
    #expect(defaults.data(forKey: "spotifyPendingAuthorization") == nil)

    await callbackController.handleCallback(
        URL(string: "menumusic://spotify-callback?code=authorization-code&state=expected-state")!
    )
    #expect(callbackController.state == .connected)
    #expect(await transport.requests.count == 1)
}

@Test @MainActor func spotifyLibraryStateUsesCurrentUnifiedEndpoint() async throws {
    let transport = QueuedSpotifyTransport(responses: [(.init("[true]".utf8), 200)])
    let (controller, cleanup) = connectedSpotifyController(transport: transport)
    defer { cleanup() }

    await controller.refreshSavedState(for: "spotify:track:abc")

    #expect(controller.libraryItemState == .saved)
    let request = try #require(await transport.requests.first)
    #expect(request.httpMethod == "GET")
    #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer access")
    #expect(request.url?.path == "/v1/me/library/contains")
    #expect(URLComponents(url: try #require(request.url), resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "spotify:track:abc")
}

@Test @MainActor func spotifyLibraryToggleSavesAndRollsBackOnFailure() async throws {
    let transport = QueuedSpotifyTransport(responses: [
        (.init("[false]".utf8), 200),
        (Data(), 500),
    ])
    let (controller, cleanup) = connectedSpotifyController(transport: transport)
    defer { cleanup() }
    await controller.refreshSavedState(for: "spotify:track:abc")

    await controller.toggleSavedState(for: "spotify:track:abc")

    #expect(controller.libraryItemState == .notSaved)
    #expect(controller.libraryErrorMessage == SpotifyAccountError.libraryRequestFailed(500).localizedDescription)
    let requests = await transport.requests
    #expect(requests.count == 2)
    #expect(requests[1].httpMethod == "PUT")
    #expect(requests[1].url?.path == "/v1/me/library")
}

@MainActor
private func connectedSpotifyController(
    transport: any SpotifyHTTPTransport
) -> (SpotifyAccountController, () -> Void) {
    let suiteName = "SpotifyLibraryTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.set("client-id", forKey: "spotifyWebAPIClientID")
    let credentialStore = TestSpotifyCredentialStore(
        credential: SpotifyOAuthCredential(
            accessToken: "access",
            refreshToken: "refresh",
            expiresAt: Date().addingTimeInterval(3600),
            scope: "user-library-read user-library-modify"
        )
    )
    let controller = SpotifyAccountController(
        defaults: defaults,
        credentialStore: credentialStore,
        transport: transport
    )
    return (controller, { defaults.removePersistentDomain(forName: suiteName) })
}

private final class TestSpotifyCredentialStore: SpotifyCredentialStoring, @unchecked Sendable {
    var credential: SpotifyOAuthCredential?

    init(credential: SpotifyOAuthCredential? = nil) {
        self.credential = credential
    }

    func load() -> SpotifyOAuthCredential? { credential }
    func save(_ credential: SpotifyOAuthCredential) { self.credential = credential }
    func delete() { credential = nil }
}

private actor QueuedSpotifyTransport: SpotifyHTTPTransport {
    private(set) var requests: [URLRequest] = []
    private var responses: [(Data, Int)]

    init(responses: [(Data, Int)]) {
        self.responses = responses
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        requests.append(request)
        let (data, statusCode) = responses.removeFirst()
        return (
            data,
            HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: nil, headerFields: nil)!
        )
    }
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
