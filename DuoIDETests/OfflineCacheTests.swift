import Foundation
import Testing
@testable import DuoIDE

private func tempCache() -> OfflineCache {
    OfflineCache(directory: .temporaryDirectory.appending(path: "OfflineCacheTests-\(UUID().uuidString)"))
}

struct OfflineCacheTests {
    @Test func roundTripsAndOverwrites() {
        let cache = tempCache()
        defer { cache.clear() }
        #expect(cache.load([Branch].self, for: "k") == nil)
        cache.save([Branch(name: "main")], for: "k")
        cache.save([Branch(name: "main"), Branch(name: "dev")], for: "k")
        #expect(cache.load([Branch].self, for: "k")?.map(\.name) == ["main", "dev"])
    }

    @Test func oddKeysStayApartAndInsideTheDirectory() {
        let cache = tempCache()
        defer { cache.clear() }
        let keys = ["../../escape", "a/b", "a_b", "A/b", "é 日本 ?#%", ".", "", String(repeating: "long/", count: 400)]
        for key in keys { cache.save(key, for: key) }
        for key in keys {
            #expect(cache.load(String.self, for: key) == key)
            #expect(cache.file(key).deletingLastPathComponent().path == cache.directory.path)
        }
    }

    @Test func corruptEntryIsNoCopy() throws {
        let cache = tempCache()
        defer { cache.clear() }
        cache.save("fine", for: "k")
        try Data("{".utf8).write(to: cache.file("k"))
        #expect(cache.load(String.self, for: "k") == nil)
    }
}

/// Answers by the client's token, so tests share no state. Anything it doesn't claim goes to FixtureProtocol.
private final class FailingProtocol: URLProtocol {
    private static func token(_ request: URLRequest) -> String {
        request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "") ?? ""
    }
    override class func canInit(with request: URLRequest) -> Bool { token(request) != "online" }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        switch Self.token(request) {
        case "offline":
            // The branch named "slow" fails late, to lose a race.
            if request.url!.path.contains("slow") { Thread.sleep(forTimeInterval: 0.3) }
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        case "cancelled": client?.urlProtocol(self, didFailWithError: URLError(.cancelled))
        case "garbled": answer(200, "not json")
        case "commit" where request.httpMethod == "PUT": answer(200, #"{"content":{"path":"README.md","sha":"new-sha"}}"#)
        case "commit": client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
        case let status: answer(Int(status)!, "")
        }
    }

    private func answer(_ status: Int, _ body: String) {
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!,
                            cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

@MainActor struct OfflineModelTests {
    private let cache = tempCache()

    private func client(_ token: String) -> GitHubClient {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FailingProtocol.self, FixtureProtocol.self]
        return GitHubClient(token: token, session: URLSession(configuration: config))
    }

    /// A fresh model on the shared copy, like a relaunch.
    private func model(_ token: String) -> AppModel {
        let model = AppModel(tokenKey: "offline-tests-token", cache: cache)
        model.client = client(token)
        return model
    }

    /// One online run that opens the default branch, `branch` and README.md on it.
    private func onlineRun(branch: String = "agent/fix-login") async throws -> Repo {
        let model = model("online")
        await model.loadRepos()
        let repo = try #require(model.repos.first)
        await model.open(repo)
        await model.open(branch: branch)
        _ = try await model.loadFile("README.md")
        #expect(!model.isOffline)
        return repo
    }

    @Test func relaunchOfflineShowsTheCopy() async throws {
        defer { cache.clear() }
        _ = try await onlineRun()
        let model = model("offline")
        await model.loadRepos()
        await model.open(try #require(model.repos.first))
        #expect(model.branch == "main" && !model.tree.isEmpty && model.changes.isEmpty)
        await model.open(branch: "agent/fix-login")
        #expect(model.branches.count == 2 && !model.tree.isEmpty && model.changes.count == 3)
        #expect(try await model.loadFile("README.md").text?.hasPrefix("# Hello-World") == true)
        #expect(model.isOffline && model.error == nil && !model.isLoading)

        await #expect(throws: NotSavedError.self) { try await model.loadFile("Sources/main.swift") }
        await model.open(branch: "never-opened")
        #expect(model.tree.isEmpty && model.error?.contains("isn't saved for offline") == true)

        model.client = client("online")
        await model.open(branch: "agent/fix-login")
        #expect(!model.isOffline && model.error == nil)
    }

    @Test func opensASavedBranchWhenTheDefaultWasNot() async throws {
        defer { cache.clear() }
        let online = model("online")
        await online.loadRepos()
        let repo = try #require(online.repos.first)
        online.repo = repo
        await online.open(branch: "agent/fix-login")
        cache.save([Branch(name: "main"), Branch(name: "agent/fix-login")], for: "branches\n\(repo.fullName)")

        let model = model("offline")
        await model.open(repo)
        #expect(model.branch == "agent/fix-login" && !model.tree.isEmpty)
    }

    @Test(arguments: ["401", "404", "409", "500", "garbled", "cancelled"])
    func otherFailuresIgnoreTheCopy(token: String) async throws {
        defer { cache.clear() }
        let repo = try await onlineRun()
        let model = model(token)
        (model.repo, model.branch) = (repo, "agent/fix-login")
        let error = await #expect(throws: (any Error).self) { try await model.loadFile("README.md") }
        #expect(!(error is NotSavedError) && !model.isOffline)
        await model.reload()
        #expect(model.tree.isEmpty && !model.isOffline)
        #expect(model.isSignedIn == (token != "401"))
    }

    @Test func newerPickBeatsASlowerCopy() async throws {
        defer { cache.clear() }
        let repo = try await onlineRun(branch: "slow")
        let model = model("offline")
        model.repo = repo
        let slow = Task { await model.open(branch: "slow") }
        while model.branch != "slow" { await Task.yield() }
        await model.open(branch: "main")
        await slow.value
        #expect(model.branch == "main" && !model.tree.isEmpty && model.changes.isEmpty)
    }

    @Test func commitUpdatesTheCopy() async throws {
        defer { cache.clear() }
        let repo = try await onlineRun()
        let model = model("commit")
        (model.repo, model.branch) = (repo, "agent/fix-login")
        _ = try await model.commit(path: "README.md", text: "edited é", sha: "sha-README.md", message: "m")
        let copy = try await model.loadFile("README.md")
        #expect(model.isOffline && copy.text == "edited é" && copy.sha == "new-sha")
    }

    @Test func failedWriteDoesNotBreakTheLoad() async throws {
        let blocker = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: blocker)
        defer { try? FileManager.default.removeItem(at: blocker) }
        let model = AppModel(tokenKey: "offline-tests-token", cache: OfflineCache(directory: blocker.appending(path: "x")))
        model.client = client("online")
        await model.loadRepos()
        #expect(model.repos.count == 1 && model.error == nil)
    }

    @Test func signOutDeletesTheCopy() async throws {
        _ = try await onlineRun()
        #expect(FileManager.default.fileExists(atPath: cache.directory.path))
        let model = model("offline")
        await model.loadRepos()
        model.signOut()
        #expect(!FileManager.default.fileExists(atPath: cache.directory.path) && !model.isOffline)
    }
}
