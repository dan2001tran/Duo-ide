import Foundation

// Only the fields the app reads. Keys are snake_case on the wire (GitHubClient.decoder converts).

struct Repo: Codable, Hashable, Identifiable, Sendable {
    let id: Int
    let name: String
    let fullName: String          // "owner/name", used in API paths
    let defaultBranch: String
}

struct Branch: Codable, Hashable, Identifiable, Sendable {
    let name: String
    var id: String { name }
}

/// GET /repos/{owner}/{repo}/git/trees/{branch}?recursive=1
struct Tree: Codable, Sendable {
    let tree: [TreeEntry]
    let truncated: Bool           // true when the repo is too big for one recursive call
}

struct TreeEntry: Codable, Hashable, Identifiable, Sendable {
    let path: String
    let type: String              // "blob" file, "tree" folder, "commit" submodule
    var id: String { path }
}

/// GET /repos/{owner}/{repo}/contents/{path}?ref={branch}
struct FileContent: Codable, Sendable {
    let path: String
    let sha: String               // pass to updateFile; GitHub rejects the commit if the file changed since
    let size: Int
    let encoding: String?         // "base64", or "none" for files over 1 MB (content is then empty)
    let content: String?

    var data: Data? {
        guard encoding == "base64", let content else { return nil }
        return Data(base64Encoded: content, options: .ignoreUnknownCharacters)
    }

    /// nil for binary (non-UTF-8) or too-large files.
    var text: String? { data.flatMap { String(data: $0, encoding: .utf8) } }
}

/// GET /repos/{owner}/{repo}/compare/{base}...{head}
struct Comparison: Codable, Sendable {
    let files: [ChangedFile]?
}

struct ChangedFile: Codable, Hashable, Identifiable, Sendable {
    let filename: String
    let status: String            // "added", "removed", "modified", "renamed", ...
    let additions: Int
    let deletions: Int
    let patch: String?            // unified diff hunks; missing for binary or very large diffs
    let previousFilename: String? // renames only
    var id: String { filename }
}

/// PUT /repos/{owner}/{repo}/contents/{path}
struct UpdateFileRequest: Codable, Sendable {
    let message: String
    let content: String           // base64
    let sha: String
    let branch: String
}

struct CommitResult: Codable, Sendable {
    struct Content: Codable, Sendable { let path: String; let sha: String }
    let content: Content          // the file's new blob sha, for the next edit
}

/// GET /user
struct User: Codable, Sendable {
    let login: String
}

/// POST https://github.com/login/device/code with Accept: application/json
struct DeviceCode: Codable, Sendable {
    let deviceCode: String
    let userCode: String          // what the user types on GitHub, like "WDJB-MJHT"
    let verificationUri: URL
    let expiresIn: Int            // seconds
    let interval: Int             // seconds to wait between polls
}

/// POST https://github.com/login/oauth/access_token with Accept: application/json
struct TokenResponse: Codable, Sendable {
    let accessToken: String?
    let error: String?
    let errorDescription: String?
}
