import Foundation
import Observation

/// GitHub OAuth device flow: the app shows a short code, the user enters it on github.com, and the app
/// polls until GitHub hands over a token. It needs only the public client ID, so no secret ships in the app.
struct GitHubAuth: Sendable {
    let clientID: String
    var session: URLSession = .shared
    /// Tests replace this so polling doesn't really wait.
    var sleep: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    /// Reads the ID that Secrets.xcconfig puts into Info.plist.
    static func fromBundle(_ bundle: Bundle = .main) throws -> GitHubAuth {
        try GitHubAuth(infoValue: bundle.object(forInfoDictionaryKey: "GitHubClientID"))
    }

    /// What the sign-in screen uses; nil when the build has no client ID.
    static var current: GitHubAuth? {
#if DEBUG
        if CommandLine.arguments.contains("-fixtureNoClientID") { return nil }
        if CommandLine.arguments.contains("-fixtureSignIn") { return GitHubAuth(clientID: "fixture", session: FixtureProtocol.session()) }
#endif
        return try? fromBundle()
    }

    init(clientID: String, session: URLSession = .shared) {
        self.clientID = clientID
        self.session = session
    }

    init(infoValue: Any?) throws {
        guard let id = infoValue as? String, !id.isEmpty else { throw AuthError.notConfigured }
        self.init(clientID: id)
    }

    func requestDeviceCode() async throws -> DeviceCode {
        let data: Data
        do {
            data = try await post("https://github.com/login/device/code", ["client_id": clientID, "scope": "repo"])
        } catch { throw APIError.transport(error) }
        if let code = try? GitHubClient.decoder.decode(DeviceCode.self, from: data) { return code }
        let failure = try? GitHubClient.decoder.decode(TokenResponse.self, from: data)
        throw AuthError.github(failure?.errorDescription ?? failure?.error ?? "GitHub sent no code. Try again later.")
    }

    /// Polls until the user approves or refuses the code, or it runs out. Cancel the task to stop.
    func token(for code: DeviceCode) async throws -> String {
        let deadline = ContinuousClock.now + .seconds(code.expiresIn)
        var interval = code.interval
        while ContinuousClock.now < deadline {
            try await sleep(.seconds(interval))
            // The user is in the browser now, so iOS may suspend the app and drop a request. Ask again next time round.
            guard let data = try? await post("https://github.com/login/oauth/access_token", [
                "client_id": clientID,
                "device_code": code.deviceCode,
                "grant_type": "urn:ietf:params:oauth:grant-type:device_code",
            ]), let reply = try? GitHubClient.decoder.decode(TokenResponse.self, from: data) else {
                try Task.checkCancellation()
                continue
            }
            try Task.checkCancellation()
            if let token = reply.accessToken { return token }
            switch reply.error {
            case "authorization_pending": continue
            case "slow_down": interval += 5
            case "expired_token": throw AuthError.expired
            case "access_denied": throw AuthError.denied
            default: throw AuthError.github(reply.errorDescription ?? reply.error ?? "GitHub sent no token.")
            }
        }
        throw AuthError.expired
    }

    private func post(_ url: String, _ fields: KeyValuePairs<String, String>) async throws -> Data {
        var req = URLRequest(url: URL(string: url)!)
        req.httpMethod = "POST"
        req.timeoutInterval = 15   // the sign-in button waits on this
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = Data((form.percentEncodedQuery ?? "").utf8)
        return try await session.data(for: req).0
    }
}

/// One device-flow sign-in at a time: the code to show, and why the last attempt failed.
@Observable @MainActor
final class DeviceSignIn {
    private(set) var code: DeviceCode?
    private(set) var failure: String?
    private var attempt: Task<Void, Never>?
    var isRunning: Bool { attempt != nil }

    func start(_ auth: GitHubAuth, signedIn: @escaping (String) -> Void) {
        cancel()
        failure = nil
        attempt = Task {
            do {
                let code = try await auth.requestDeviceCode()
                try Task.checkCancellation()
                self.code = code
                let token = try await auth.token(for: code)
                try Task.checkCancellation()
                signedIn(token)
            } catch {
                guard !Task.isCancelled else { return }   // cancel() already reset, and a newer attempt may be running
                failure = error.localizedDescription
            }
            (code, attempt) = (nil, nil)
        }
    }

    func cancel() {
        attempt?.cancel()
        (code, attempt) = (nil, nil)
    }
}

enum AuthError: LocalizedError, Equatable {
    case notConfigured
    case expired
    case denied
    case tokenRejected
    case github(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "GitHub sign-in isn’t set up in this build. Use Sign in with Token instead."
        case .expired: "The code ran out before it was used. Sign in again to get a new one."
        case .denied: "The sign-in was cancelled on GitHub."
        case .tokenRejected: "GitHub didn’t accept this token. Check that you copied all of it and that it hasn’t expired."
        case .github(let message): "GitHub sign-in failed: \(message)"
        }
    }
}
