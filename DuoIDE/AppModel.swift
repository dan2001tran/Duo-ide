import Foundation
import Observation

enum ViewMode: String {
    case file, diff, edit
}

/// Shared state: who is signed in, which repo, branch and file are open, what the branch changed,
/// and how the open file is shown. Views read it from the environment and call its loaders.
@Observable @MainActor
final class AppModel {
    private static let tokenKey = "github-token"

    var client: GitHubClient? = Keychain.get(tokenKey).map { GitHubClient(token: $0) }
    var repos: [Repo] = []
    var repo: Repo?
    var branches: [Branch] = []
    var branch: String?
    var tree: [TreeEntry] = []
    var treeTruncated = false
    /// Files that differ between `branch` and the repo's default branch; empty on the default branch.
    var changes: [ChangedFile] = []
    var selectedPath: String?
    var mode = ViewMode.file
    var isLoading = false
    var error: String?
    let drafts = DraftStore()

    var isSignedIn: Bool { client != nil }

    func signIn(token: String) {
        Keychain.set(Self.tokenKey, token)
        client = GitHubClient(token: token)
    }

    func signOut() {
        Keychain.set(Self.tokenKey, "")
        client = nil
        repos = []; repo = nil; branches = []; branch = nil
        tree = []; treeTruncated = false; changes = []; selectedPath = nil; mode = .file
    }

    func loadRepos() async {
        await run { client in repos = try await client.repos() }
    }

    /// Opens a repo on its default branch.
    func open(_ repo: Repo) async {
        self.repo = repo
        await run { client in branches = try await client.branches(repo) }
        await open(branch: repo.defaultBranch)
    }

    /// Loads the branch's tree and what it changed against the default branch.
    func open(branch: String) async {
        self.branch = branch
        selectedPath = nil
        await reload()
    }

    /// Refetches the current branch's tree and changes, keeping the open file.
    func reload() async {
        guard let repo, let branch else { return }
        await run { client in
            async let tree = client.tree(repo, branch: branch)
            let c = branch == repo.defaultBranch ? nil : try await client.compare(repo, base: repo.defaultBranch, head: branch)
            let t = try await tree
            guard self.repo == repo, self.branch == branch else { return }   // a newer pick won the race
            self.tree = t.tree
            treeTruncated = t.truncated
            changes = c?.files ?? []
        }
    }

    func change(for path: String) -> ChangedFile? {
        changes.first { $0.filename == path }
    }

    /// The file at `path` on the current branch. `FileContent.sha` is what `commit` needs.
    func loadFile(_ path: String) async throws -> FileContent {
        guard let client, let repo, let branch else { throw APIError.unauthorized }
        return try await client.file(repo, path: path, ref: branch)
    }

    /// Commits one file to the current branch, then reloads the tree and changes.
    /// Throws `APIError.conflict` when the file changed on GitHub after `sha` was read.
    func commit(path: String, text: String, sha: String, message: String) async throws -> CommitResult {
        guard let client, let repo, let branch else { throw APIError.unauthorized }
        let result = try await client.updateFile(repo, path: path, text: text, sha: sha, branch: branch, message: message)
        await reload()   // not open(branch:): clearing the selection would tear down the editor mid-commit
        return result
    }

#if DEBUG
    /// `-fixtures`: signs in to FixtureProtocol's canned repo on its agent branch and opens a file.
    func loadFixtures() async {
        client = GitHubClient(token: "fixtures", session: FixtureProtocol.session())
        await loadRepos()
        guard let repo = repos.first else { return }
        await open(repo)
        await open(branch: "agent/fix-login")
        let path = UserDefaults.standard.string(forKey: "fixturePath") ?? "Sources/Login.swift"
        selectedPath = path.isEmpty ? nil : path   // "" leaves the tree showing
        mode = UserDefaults.standard.string(forKey: "fixtureMode").flatMap(ViewMode.init) ?? .file
    }
#endif

    /// Runs a load, tracking `isLoading` and `error`; a rejected token signs out.
    private func run(_ work: (GitHubClient) async throws -> Void) async {
        guard let client else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await work(client)
            error = nil
        } catch APIError.unauthorized {
            signOut()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
