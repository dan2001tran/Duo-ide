import Foundation

enum APIError: LocalizedError {
    case unauthorized
    case conflict
    case server(Int, String)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .unauthorized: "GitHub rejected the sign-in. Sign in again."
        case .conflict: "The file changed on GitHub since you opened it. Reload it and make the edit again."
        case .server(let code, let msg): "GitHub error \(code): \(msg)"
        case .transport(let e): "Couldn't reach GitHub. \(e.localizedDescription)"
        }
    }
}

/// Thin client for the GitHub REST API. One method per call, no caching.
struct GitHubClient: Sendable {
    var token: String
    var session: URLSession = .shared

    static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }()

    func user() async throws -> User {
        try await send("GET", "/user")
    }

    // shortcut: first 100 repos and branches only, add Link-header paging when Dan has more
    func repos() async throws -> [Repo] {
        try await send("GET", "/user/repos", query: [("per_page", "100"), ("sort", "updated")])
    }

    func branches(_ repo: Repo) async throws -> [Branch] {
        try await send("GET", "/repos/\(repo.fullName)/branches", query: [("per_page", "100")])
    }

    func tree(_ repo: Repo, branch: String) async throws -> Tree {
        try await send("GET", "/repos/\(repo.fullName)/git/trees/\(branch)", query: [("recursive", "1")])
    }

    func file(_ repo: Repo, path: String, ref: String) async throws -> FileContent {
        try await send("GET", "/repos/\(repo.fullName)/contents/\(path)", query: [("ref", ref)])
    }

    // shortcut: GitHub lists at most 300 changed files per compare, page it if agents touch more
    func compare(_ repo: Repo, base: String, head: String) async throws -> Comparison {
        try await send("GET", "/repos/\(repo.fullName)/compare/\(base)...\(head)")
    }

    /// Commits `text` as the new content of `path`. `sha` is the blob sha the edit started from;
    /// if the file has changed on GitHub since, this throws `.conflict`.
    func updateFile(_ repo: Repo, path: String, text: String, sha: String, branch: String, message: String) async throws -> CommitResult {
        let body = UpdateFileRequest(message: message, content: Data(text.utf8).base64EncodedString(), sha: sha, branch: branch)
        return try await send("PUT", "/repos/\(repo.fullName)/contents/\(path)", body: JSONEncoder().encode(body))
    }

    private func send<Out: Decodable>(_ method: String, _ path: String, query: [(String, String)] = [], body: Data? = nil) async throws -> Out {
        var components = URLComponents(string: "https://api.github.com")!
        components.path = path    // percent-encodes spaces and the like in file paths and branch names
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        var req = URLRequest(url: components.url!)
        req.httpMethod = method
        req.cachePolicy = .reloadIgnoringLocalCacheData   // a reload after a conflict must see the new sha
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
        }
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.transport(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: return try Self.decoder.decode(Out.self, from: data)
        case 401: throw APIError.unauthorized
        case 409: throw APIError.conflict
        default: throw APIError.server(status, String(decoding: data, as: UTF8.self))
        }
    }
}
