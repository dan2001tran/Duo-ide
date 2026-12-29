#if DEBUG
import Foundation

/// Launch with `-fixtures` to answer every GitHub call from the canned repo below, for screenshots
/// without a sign-in. `-fixturePath <path>` and `-fixtureMode file|diff|edit` pick what opens.
/// Commits always answer 409, so the conflict state can be seen too. Dictation answers "dictatedText",
/// or a rejected key when the saved key is the word "rejected". Add `-fixturesOffline` to fail every call
/// as if there were no network; run once without it first, so there is a saved copy to show.
/// `-fixtureSignIn` keeps the app signed out with a canned GitHub code that is never approved, and rejects
/// the token "rejected". `-fixtureNoClientID` shows the sign-in screen of a build without a client ID.
final class FixtureProtocol: URLProtocol {
    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureProtocol.self]
        return URLSession(configuration: config)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        if CommandLine.arguments.contains("-fixturesOffline") {
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
            return
        }
        let (status, body) = Self.answer(request)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    private static func answer(_ request: URLRequest) -> (Int, Data) {
        let path = request.url!.path
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        func ok(_ value: some Encodable) -> (Int, Data) { (200, try! encoder.encode(value)) }
        let repo = Repo(id: 1, name: "Hello-World", fullName: "octocat/Hello-World", defaultBranch: "main")

        if request.url!.host() == "api.openai.com" {
            let rejected = request.value(forHTTPHeaderField: "Authorization") == "Bearer rejected"
            return rejected ? (401, Data()) : ok(["text": "dictatedText"])
        }
        if path == "/login/device/code" {
            return ok(DeviceCode(deviceCode: "device", userCode: "WDJB-MJHT", verificationUri: URL(string: "https://github.com/login/device")!,
                                 expiresIn: 900, interval: 5))
        }
        if path == "/login/oauth/access_token" { return ok(["error": "authorization_pending"]) }
        if path == "/user" {
            return request.value(forHTTPHeaderField: "Authorization") == "Bearer rejected" ? (401, Data()) : ok(User(login: "octocat"))
        }
        if request.httpMethod == "PUT" { return (409, Data()) }
        if path == "/user/repos" { return ok([repo]) }
        if path.hasSuffix("/branches") { return ok([Branch(name: "main"), Branch(name: "agent/fix-login")]) }
        if path.contains("/git/trees/") {
            return ok(Tree(tree: [
                TreeEntry(path: "README.md", type: "blob"),
                TreeEntry(path: "Assets", type: "tree"),
                TreeEntry(path: "Assets/logo.png", type: "blob"),
                TreeEntry(path: "Data", type: "tree"),
                TreeEntry(path: "Data/big.json", type: "blob"),
                TreeEntry(path: "Sources", type: "tree"),
                TreeEntry(path: "Sources/Login.swift", type: "blob"),
                TreeEntry(path: "Sources/main.swift", type: "blob"),
            ], truncated: false))
        }
        if path.contains("/compare/") {
            return ok(Comparison(files: [
                ChangedFile(filename: "Sources/Login.swift", status: "modified", additions: 5, deletions: 1, patch: loginPatch, previousFilename: nil),
                ChangedFile(filename: "Sources/Legacy/Session.swift", status: "removed", additions: 0, deletions: 3,
                            patch: "@@ -1,3 +0,0 @@\n-struct Session {\n-    var token: String\n-}", previousFilename: nil),
                ChangedFile(filename: "Assets/logo.png", status: "added", additions: 0, deletions: 0, patch: nil, previousFilename: nil),
            ]))
        }
        guard let range = path.range(of: "/contents/") else { return (404, Data()) }
        let file = String(path[range.upperBound...])
        func content(_ data: Data, size: Int? = nil, encoding: String = "base64") -> (Int, Data) {
            ok(FileContent(path: file, sha: "sha-\(file)", size: size ?? data.count, encoding: encoding,
                           content: encoding == "none" ? "" : data.base64EncodedString()))
        }
        switch file {
        case "Sources/Login.swift": return content(Data(login.utf8))
        case "Sources/main.swift": return content(Data("print(\"hello\")\n".utf8))
        case "README.md": return content(Data("# Hello-World\n\nA fixture repo for Duo IDE.\n".utf8))
        case "Assets/logo.png": return content(Data([0x89, 0x50, 0x4E, 0x47, 0xFF, 0xFE]))
        case "Data/big.json": return content(Data(), size: 2_400_000, encoding: "none")
        default: return (404, Data())
        }
    }

    private static let login = """
    import Foundation

    /// Signs a user in with a username and password against the auth server.
    struct LoginService {
        let baseURL: URL
        let session: URLSession

        init(baseURL: URL, session: URLSession = .shared) {
            self.baseURL = baseURL
            self.session = session
        }

        func login(user: String, password: String) async throws -> Token {
            guard !user.isEmpty, !password.isEmpty else { throw LoginError.missingCredentials }
            var request = URLRequest(url: baseURL.appending(path: "login"))
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONEncoder().encode(["user": user, "password": password])
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw LoginError.badResponse }
            switch http.statusCode {
            case 200: return try JSONDecoder().decode(Token.self, from: data)
            case 401: throw LoginError.wrongPassword
            case 429: throw LoginError.rateLimited
            default: throw LoginError.badResponse
            }
        }
    }

    struct Token: Decodable {
        let value: String
        let expiresAt: Date
    }

    enum LoginError: Error {
        case missingCredentials
        case wrongPassword
        case rateLimited
        case badResponse
    }

    """

    private static let loginPatch = """
    @@ -11,15 +11,17 @@ struct LoginService {
         }
    \u{20}
         func login(user: String, password: String) async throws -> Token {
    +        guard !user.isEmpty, !password.isEmpty else { throw LoginError.missingCredentials }
             var request = URLRequest(url: baseURL.appending(path: "login"))
             request.httpMethod = "POST"
             request.setValue("application/json", forHTTPHeaderField: "Content-Type")
             request.httpBody = try JSONEncoder().encode(["user": user, "password": password])
             let (data, response) = try await session.data(for: request)
    -        let http = response as! HTTPURLResponse
    +        guard let http = response as? HTTPURLResponse else { throw LoginError.badResponse }
             switch http.statusCode {
             case 200: return try JSONDecoder().decode(Token.self, from: data)
             case 401: throw LoginError.wrongPassword
    +        case 429: throw LoginError.rateLimited
             default: throw LoginError.badResponse
             }
         }
    @@ -31,6 +33,8 @@ struct Token: Decodable {
     }
    \u{20}
     enum LoginError: Error {
    +    case missingCredentials
         case wrongPassword
    +    case rateLimited
         case badResponse
     }
    """
}
#endif
