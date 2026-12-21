import CryptoKit
import Foundation

/// One GitHub OAuth web-flow sign-in with PKCE. Make a new value for each attempt so
/// `state` and `verifier` are never reused. The browser part runs in SignInView through
/// SwiftUI's `webAuthenticationSession` (ASWebAuthenticationSession).
// shortcut: client secret ships inside the app, move the code exchange to a small server before distributing beyond Dan's own phone
struct GitHubAuth: Sendable {
    static let callbackScheme = "duoide"
    static let redirectURI = "duoide://oauth"

    let clientID: String
    let clientSecret: String
    var state = Self.randomString()
    var verifier = Self.randomString()

    /// Reads the IDs that Secrets.xcconfig puts into Info.plist; nil until Dan fills them in.
    static func fromBundle(_ bundle: Bundle = .main) -> GitHubAuth? {
        guard let id = bundle.object(forInfoDictionaryKey: "GitHubClientID") as? String, !id.isEmpty,
              let secret = bundle.object(forInfoDictionaryKey: "GitHubClientSecret") as? String, !secret.isEmpty
        else { return nil }
        return GitHubAuth(clientID: id, clientSecret: secret)
    }

    var authorizeURL: URL {
        var c = URLComponents(string: "https://github.com/login/oauth/authorize")!
        c.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "scope", value: "repo"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "code_challenge", value: Self.challenge(for: verifier)),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
        ]
        return c.url!
    }

    /// Pulls the code out of `duoide://oauth?code=…&state=…`, refusing a state we didn't send.
    func code(from callback: URL) throws -> String {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state else { throw AuthError.stateMismatch }
        // GitHub form-encodes the description, so "+" means a space.
        if let error = value("error") { throw AuthError.github(value("error_description")?.replacingOccurrences(of: "+", with: " ") ?? error) }
        guard let code = value("code"), !code.isEmpty else { throw AuthError.github("GitHub sent no code.") }
        return code
    }

    func token(for code: String, session: URLSession = .shared) async throws -> String {
        var req = URLRequest(url: URL(string: "https://github.com/login/oauth/access_token")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var form = URLComponents()
        form.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "client_secret", value: clientSecret),
            URLQueryItem(name: "code", value: code),
            URLQueryItem(name: "redirect_uri", value: Self.redirectURI),
            URLQueryItem(name: "code_verifier", value: verifier),
        ]
        req.httpBody = Data((form.percentEncodedQuery ?? "").utf8)
        let data: Data
        do { (data, _) = try await session.data(for: req) } catch { throw APIError.transport(error) }
        let response = try GitHubClient.decoder.decode(TokenResponse.self, from: data)
        guard let token = response.accessToken else {
            throw AuthError.github(response.errorDescription ?? response.error ?? "GitHub sent no token.")
        }
        return token
    }

    /// S256: base64url(SHA256(verifier)) without padding.
    static func challenge(for verifier: String) -> String {
        base64URL(Data(SHA256.hash(data: Data(verifier.utf8))))
    }

    /// 32 random bytes as base64url: 43 characters, valid as both state and PKCE verifier.
    static func randomString() -> String {
        base64URL(Data(SymmetricKey(size: .bits256).withUnsafeBytes { Array($0) }))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

enum AuthError: LocalizedError, Equatable {
    case notConfigured
    case stateMismatch
    case github(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "Add the GitHub OAuth app's client ID and secret to Secrets.xcconfig and rebuild."
        case .stateMismatch: "The sign-in reply didn't match this request. Try again."
        case .github(let message): "GitHub sign-in failed: \(message)"
        }
    }
}
