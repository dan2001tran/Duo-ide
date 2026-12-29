import Foundation
import Observation

enum ViewMode: String {
    case file, diff, edit
}

/// Shared state: who is signed in, which repo, branch and file are open, what the branch changed,
/// and how the open file is shown. Views read it from the environment and call its loaders.
@Observable @MainActor
final class AppModel {
    private let tokenKey: String
    private var cache: OfflineCache

    var client: GitHubClient?
    var repos: [Repo] = []
    var repo: Repo?
    /// The local folder open instead of a repo; `repo` and `branch` are nil then.
    private(set) var folder: LocalFolder?
    var isPickingFolder = false
    var branches: [Branch] = []
    var branch: String?
    var tree: [TreeEntry] = []
    var treeTruncated = false
    /// Files that differ between `branch` and the repo's default branch; empty on the default branch.
    var changes: [ChangedFile] = []
    var selectedPath: String?
    var mode = ViewMode.file
    private var loads = 0   // a count, so an overtaken load that ends early doesn't hide the newer one
    var isLoading: Bool { loads > 0 }
    var error: String?
    let drafts: DraftStore
    /// The latest load couldn't reach GitHub, so what shows is the saved copy.
    private(set) var isOffline = false

    var isSignedIn: Bool { client != nil }

    /// What drafts are filed under: the repo, or the folder.
    var source: String { folder.map { Self.folderSource + $0.id.uuidString } ?? repo?.fullName ?? "" }
    private static let folderSource = "folder:"   // a repo's full name can't hold a colon
    var githubDrafts: [Draft] { drafts.all.filter { !$0.source.hasPrefix(Self.folderSource) } }

    /// Tests pass their own key and directory, to stay off the real token, copy and drafts.
    init(tokenKey: String = "github-token", cache: OfflineCache = OfflineCache(), drafts: DraftStore = DraftStore()) {
        self.drafts = drafts
        self.tokenKey = tokenKey
        self.cache = cache
        client = Keychain.get(tokenKey).map { GitHubClient(token: $0) }
    }

    func signIn(token: String) {
        Keychain.set(tokenKey, token)
        client = GitHubClient(token: token)
    }

    /// Signs in with a personal access token, once GitHub confirms it works.
    func signIn(pastedToken: String, session: URLSession = .shared) async throws {
        let token = pastedToken.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            _ = try await GitHubClient(token: token, session: session).user()
        } catch APIError.unauthorized {
            throw AuthError.tokenRejected
        }
        try Task.checkCancellation()
        signIn(token: token)
    }

    /// Also runs when GitHub rejects the token, so it keeps drafts; only the Sign Out button deletes those.
    func signOut() {
        Keychain.set(tokenKey, "")
        client = nil
        cache.clear()
        isOffline = false
        repos = []; repo = nil; branches = []; branch = nil
        if folder == nil { clearFiles() }
    }

    func deleteGitHubDrafts() {
        drafts.flush()
        if let open = drafts.open, !open.draft.source.hasPrefix(Self.folderSource) { drafts.open = nil }
        githubDrafts.forEach(drafts.remove)
    }

    private func clearFiles() {
        tree = []; treeTruncated = false; changes = []; selectedPath = nil; mode = .file
    }

    func open(_ folder: LocalFolder) async {
        (self.folder, repo, branch, branches) = (folder, nil, nil, [])
        isOffline = false
        clearFiles()
        await reload()
    }

    func closeFolder() {
        folder = nil
        error = nil
        clearFiles()
    }

    func loadRepos() async {
        await run { client in
            repos = try await load("repos", "The repository list") { try await client.repos() }
        }
    }

    /// Opens a repo on its default branch.
    func open(_ repo: Repo) async {
        if folder != nil { closeFolder() }
        self.repo = repo
        branches = []   // if the load fails, the picker must not offer the last repo's branches
        await run { client in
            let loaded = try await load("branches\n\(repo.fullName)", "The branch list") { try await client.branches(repo) }
            if self.repo == repo { branches = loaded }
        }
        guard self.repo == repo else { return }   // a newer pick won the race
        // Offline, start on a branch that was saved when the default one wasn't.
        let saved = isOffline ? ([repo.defaultBranch] + branches.map(\.name)).first {
            cache.load(BranchCopy.self, for: Self.key(repo, branch: $0)) != nil
        } : nil
        await open(branch: saved ?? repo.defaultBranch)
    }

    /// Loads the branch's tree and what it changed against the default branch.
    func open(branch: String) async {
        self.branch = branch
        selectedPath = nil
        tree = []; treeTruncated = false; changes = []   // if the load fails, the last branch's files must not pass for this one's
        await reload()
    }

    /// Refetches the current branch's (or folder's) tree and changes, keeping the open file.
    func reload() async {
        if let folder {
            await track {
                let fresh = try await folder.refreshed(), found = try await folder.tree()
                guard self.folder?.id == folder.id else { return }   // a newer pick won the race
                self.folder = try LocalFolder.remember(fresh)
                (tree, treeTruncated) = (found.tree, found.truncated)
            }
            return
        }
        guard let repo, let branch else { return }
        await run { client in
            let copy = try await load(Self.key(repo, branch: branch), "This branch") {
                async let tree = client.tree(repo, branch: branch)
                let c = branch == repo.defaultBranch ? nil : try await client.compare(repo, base: repo.defaultBranch, head: branch)
                return BranchCopy(tree: try await tree, comparison: c)
            }
            guard self.repo == repo, self.branch == branch else { return }   // a newer pick won the race
            tree = copy.tree.tree
            treeTruncated = copy.tree.truncated
            changes = copy.comparison?.files ?? []
        }
    }

    func change(for path: String) -> ChangedFile? {
        changes.first { $0.filename == path }
    }

    /// The file at `path` on the current branch. `FileContent.sha` is what `commit` needs.
    func loadFile(_ path: String) async throws -> FileContent {
        if let folder { return try await folder.read(path) }
        guard let client, let repo, let branch else { throw APIError.unauthorized }
        return try await load(Self.key(repo, branch: branch, path: path), "This file") {
            try await client.file(repo, path: path, ref: branch)
        }
    }

    /// Commits one file to the current branch, then reloads the tree and changes.
    /// Throws `APIError.conflict` when the file changed on GitHub after `sha` was read.
    func commit(path: String, text: String, sha: String, message: String) async throws -> CommitResult {
        guard let client, let repo, let branch else { throw APIError.unauthorized }
        let result = try await client.updateFile(repo, path: path, text: text, sha: sha, branch: branch, message: message)
        if self.client?.token == client.token {
            let data = Data(text.utf8)
            cache.save(FileContent(path: path, sha: result.content.sha, size: data.count, encoding: "base64", content: data.base64EncodedString()),
                       for: Self.key(repo, branch: branch, path: path))
        }
        await reload()   // not open(branch:): clearing the selection would tear down the editor mid-commit
        return result
    }

#if DEBUG
    /// `-fixtures`: signs in to FixtureProtocol's canned repo on its agent branch and opens a file.
    func loadFixtures() async {
        cache = OfflineCache(directory: .cachesDirectory.appending(path: "OfflineFixtures"))   // keeps the canned repo out of the real copy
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

    /// One entry for both, so a saved tree and its changes always match.
    private struct BranchCopy: Codable {
        let tree: Tree
        let comparison: Comparison?
    }

    /// Newlines can't appear in repo or branch names, so keys can't collide.
    private static func key(_ repo: Repo, branch: String, path: String? = nil) -> String {
        ["branch", repo.fullName, branch, path].compactMap { $0 }.joined(separator: "\n")
    }

    /// What is open. A load that ends after this changed was overtaken and must not report `error` or `isOffline`.
    private var place: [String?] { [client?.token, repo?.fullName, branch, folder?.id.uuidString] }

    /// Loads from GitHub and keeps a copy. The copy is read only when GitHub can't be reached.
    private func load<T: Codable>(_ key: String, _ what: String, from fetch: () async throws -> T) async throws -> T {
        let start = place
        func report(offline: Bool) { if place == start { isOffline = offline } }
        do {
            let value = try await fetch()
            report(offline: false)
            if client?.token == start[0] { cache.save(value, for: key) }   // signing out mid-load must leave no copy behind
            return value
        } catch APIError.transport(let reason) {
            if reason is CancellationError || (reason as? URLError)?.code == .cancelled { throw APIError.transport(reason) }
            report(offline: true)
            guard client?.token == start[0], let copy = cache.load(T.self, for: key) else { throw NotSavedError(what: what) }
            return copy
        } catch {
            report(offline: false)   // GitHub answered, just not with what we asked for
            throw error
        }
    }

    private func run(_ work: (GitHubClient) async throws -> Void) async {
        guard let client else { return }
        await track { try await work(client) }
    }

    /// Runs a load, tracking `isLoading` and `error`; a rejected token signs out.
    private func track(_ work: () async throws -> Void) async {
        let start = place
        loads += 1
        defer { loads -= 1 }
        do {
            try await work()
            if place == start { error = nil }
        } catch APIError.unauthorized {
            signOut()
        } catch {
            if place == start { self.error = error.localizedDescription }
        }
    }
}
