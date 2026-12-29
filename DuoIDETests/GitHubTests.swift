import Foundation
import Testing
@testable import DuoIDE

private final class Token {}

private func fixture<T: Decodable>(_ name: String, as: T.Type = T.self) throws -> T {
    let url = try #require(Bundle(for: Token.self).url(forResource: name, withExtension: "json"))
    return try GitHubClient.decoder.decode(T.self, from: Data(contentsOf: url))
}

struct ModelDecodingTests {
    @Test func repos() throws {
        let repo = try #require(try fixture("repos", as: [Repo].self).first)
        #expect(repo.fullName == "octocat/Hello-World")
        #expect(repo.defaultBranch == "main")
    }

    @Test func branches() throws {
        #expect(try fixture("branches", as: [Branch].self).map(\.name) == ["main", "agent/fix-login"])
    }

    @Test func tree() throws {
        let tree = try fixture("tree", as: Tree.self)
        #expect(!tree.truncated)
        #expect(tree.tree.map(\.type) == ["blob", "tree", "blob"])
    }

    @Test func contentsDecodesWrappedBase64() throws {
        let file = try fixture("contents", as: FileContent.self)
        #expect(file.text == "print(\"hello\")\n")
        #expect(file.sha == "7c258a9869f33c1e1e1f74fbb32f07c86cb5a75b")
    }

    @Test func compare() throws {
        let files = try #require(try fixture("compare", as: Comparison.self).files)
        #expect(files[0].patch?.hasPrefix("@@ -1 +1 @@") == true)
        #expect(files[0].additions == 1 && files[0].deletions == 1)
        #expect(files[1].previousFilename == "Sources/Auth.swift")
        #expect(files[1].patch == nil)
    }

    @Test func update() throws {
        let result = try fixture("update", as: CommitResult.self)
        #expect(result.content.sha == "95b966ae1c166bd92f8ae7d1c313e738c731dfc3")
    }

    @Test func token() throws {
        #expect(try fixture("token", as: TokenResponse.self).accessToken == "gho_16C7e42F292c6912E7710c838347Ae178B4a")
    }
}

/// Plays back `replies` in order and records what was asked. A nil reply is a dropped connection.
private final class ScriptedProtocol: URLProtocol {
    nonisolated(unsafe) static var replies: [String?] = []
    nonisolated(unsafe) static var status = 200
    nonisolated(unsafe) static var requests: [(request: URLRequest, form: [String: String])] = []

    static func session(_ replies: [String?], status: Int = 200) -> URLSession {
        (self.replies, self.status, requests) = (replies, status, [])
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [ScriptedProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        var form = URLComponents()
        form.percentEncodedQuery = request.httpBodyStream.map { stream in
            stream.open()
            defer { stream.close() }
            var bytes = [UInt8](repeating: 0, count: 4096)
            let count = stream.read(&bytes, maxLength: bytes.count)
            return String(decoding: bytes.prefix(max(0, count)), as: UTF8.self)
        }
        Self.requests.append((request, Dictionary(uniqueKeysWithValues: (form.queryItems ?? []).map { ($0.name, $0.value ?? "") })))
        guard !Self.replies.isEmpty, let reply = Self.replies.removeFirst() else {
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: Self.status, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

private actor Waits {
    var all: [Duration] = []
    func add(_ wait: Duration) { all.append(wait) }
}

// Serialized: the scripted replies are shared.
@Suite(.serialized) struct GitHubSignInTests {
    private let pending = #"{"error":"authorization_pending"}"#
    private let slowDown = #"{"error":"slow_down","interval":10}"#
    private let success = #"{"access_token":"gho_x","token_type":"bearer","scope":"repo"}"#
    private let deviceCode = #"{"device_code":"dev","user_code":"WDJB-MJHT","verification_uri":"https://github.com/login/device","expires_in":900,"interval":5}"#
    private let waits = Waits()

    private func auth(_ replies: String?...) -> GitHubAuth {
        var auth = GitHubAuth(clientID: "abc123", session: ScriptedProtocol.session(replies))
        auth.sleep = { [waits] in await waits.add($0) }
        return auth
    }

    private func code(expiresIn: Int = 900) -> DeviceCode {
        DeviceCode(deviceCode: "dev", userCode: "WDJB-MJHT", verificationUri: URL(string: "https://github.com/login/device")!,
                   expiresIn: expiresIn, interval: 5)
    }

    @Test func requestsDeviceCode() async throws {
        let code = try await auth(deviceCode).requestDeviceCode()
        #expect(code.userCode == "WDJB-MJHT" && code.deviceCode == "dev" && code.expiresIn == 900 && code.interval == 5)
        #expect(code.verificationUri.absoluteString == "https://github.com/login/device")
        let sent = try #require(ScriptedProtocol.requests.first)
        #expect(sent.request.url?.absoluteString == "https://github.com/login/device/code")
        #expect(sent.request.httpMethod == "POST")
        #expect(sent.request.value(forHTTPHeaderField: "Accept") == "application/json")
        #expect(sent.form == ["client_id": "abc123", "scope": "repo"])
    }

    @Test func deviceCodeErrorIsShown() async {
        await #expect(throws: AuthError.github("Device Flow must be enabled.")) {
            try await auth(#"{"error":"device_flow_disabled","error_description":"Device Flow must be enabled."}"#).requestDeviceCode()
        }
    }

    @Test func pollsThroughPendingAndSlowDown() async throws {
        #expect(try await auth(pending, slowDown, pending, success).token(for: code()) == "gho_x")
        #expect(await waits.all == [.seconds(5), .seconds(5), .seconds(10), .seconds(10)])
        let sent = try #require(ScriptedProtocol.requests.last)
        #expect(sent.request.url?.absoluteString == "https://github.com/login/oauth/access_token")
        #expect(sent.form == ["client_id": "abc123", "device_code": "dev", "grant_type": "urn:ietf:params:oauth:grant-type:device_code"])
    }

    @Test func pollSurvivesDroppedConnection() async throws {
        #expect(try await auth(nil, "<html>", success).token(for: code()) == "gho_x")
    }

    @Test func expiredAndDenied() async {
        await #expect(throws: AuthError.expired) { try await auth(#"{"error":"expired_token"}"#).token(for: code()) }
        await #expect(throws: AuthError.denied) { try await auth(#"{"error":"access_denied"}"#).token(for: code()) }
        await #expect(throws: AuthError.expired) { try await auth(pending).token(for: code(expiresIn: 0)) }
    }

    @Test func cancelStopsPolling() async {
        var auth = auth()
        auth.sleep = { try await Task.sleep(for: $0) }
        let polling = Task { [auth, code = code()] in try await auth.token(for: code) }
        polling.cancel()
        await #expect(throws: CancellationError.self) { try await polling.value }
        #expect(ScriptedProtocol.requests.isEmpty)
    }

    @Test @MainActor func signInShowsTheCodeThenFinishes() async throws {
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        var auth = auth(deviceCode, success)
        auth.sleep = { _ in for await _ in gate { break } }
        let signIn = DeviceSignIn()
        var token: String?
        signIn.start(auth) { token = $0 }
        #expect(signIn.isRunning && signIn.code == nil)
        try await until { signIn.code != nil }
        #expect(signIn.code?.userCode == "WDJB-MJHT" && token == nil)
        open.yield()
        try await until { !signIn.isRunning }
        #expect(token == "gho_x" && signIn.code == nil && signIn.failure == nil)
    }

    @Test @MainActor func signInFailureIsShownAndCancelIsSilent() async throws {
        let signIn = DeviceSignIn()
        signIn.start(auth(deviceCode, #"{"error":"access_denied"}"#)) { _ in Issue.record("must not sign in") }
        try await until { !signIn.isRunning }
        #expect(signIn.failure == AuthError.denied.localizedDescription && signIn.code == nil)

        var slow = auth(deviceCode)
        slow.sleep = { _ in try await Task.sleep(for: .seconds(60)) }
        signIn.start(slow) { _ in Issue.record("must not sign in") }
        try await until { signIn.code != nil }
        signIn.cancel()
        try await Task.sleep(for: .milliseconds(100))   // the cancelled attempt gets its chance to misbehave
        #expect(!signIn.isRunning && signIn.code == nil && signIn.failure == nil)
    }

    private func until(_ done: @MainActor () -> Bool) async throws {
        for _ in 0..<200 where await !done() { try await Task.sleep(for: .milliseconds(20)) }
        try #require(await done())
    }

    @Test func missingClientID() throws {
        #expect(throws: AuthError.notConfigured) { try GitHubAuth(infoValue: nil) }
        #expect(throws: AuthError.notConfigured) { try GitHubAuth(infoValue: "") }
        #expect(try GitHubAuth(infoValue: "abc123").clientID == "abc123")
    }

    @Test func noClientSecretInTheApp() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "GitHubClientSecret") == nil)
    }

    @Test @MainActor func pastedTokenSignsInOnlyWhenGitHubAcceptsIt() async throws {
        let key = "test-token-\(UUID().uuidString)"
        defer { Keychain.set(key, "") }
        let model = AppModel(tokenKey: key)

        await #expect(throws: AuthError.tokenRejected) {
            try await model.signIn(pastedToken: "bad", session: ScriptedProtocol.session(["{}"], status: 401))
        }
        #expect(!model.isSignedIn && Keychain.get(key) == nil)

        try await model.signIn(pastedToken: " ghp_ok\n", session: ScriptedProtocol.session([#"{"login":"octocat"}"#]))
        #expect(model.isSignedIn && Keychain.get(key) == "ghp_ok")
        let sent = try #require(ScriptedProtocol.requests.first?.request)
        #expect(sent.url?.absoluteString == "https://api.github.com/user")
        #expect(sent.value(forHTTPHeaderField: "Authorization") == "Bearer ghp_ok")
    }
}
