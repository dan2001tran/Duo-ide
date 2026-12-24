import Foundation
import Testing
@testable import DuoIDE

/// Serialized: opening a folder writes the app's recent list, which each test puts back.
@MainActor @Suite(.serialized) struct FolderModelTests {
    private let root = URL.temporaryDirectory.appending(path: "FolderModelTests-\(UUID().uuidString)")

    private func withModel(_ body: (AppModel) async throws -> Void) async throws {
        let recents = UserDefaults.standard.data(forKey: "localFolders")
        try FileManager.default.createDirectory(at: root.appending(path: "project/src"), withIntermediateDirectories: true)
        try Data("let a = 1\n".utf8).write(to: root.appending(path: "project/src/a.swift"))
        defer {
            UserDefaults.standard.set(recents, forKey: "localFolders")
            try? FileManager.default.removeItem(at: root)
        }
        try await body(AppModel(tokenKey: "folder-model-tests", cache: OfflineCache(directory: root.appending(path: "cache")),
                                drafts: DraftStore(directory: root.appending(path: "drafts"))))
    }

    @Test func opensAFolderWithoutSigningIn() async throws {
        try await withModel { model in
            model.mode = .diff
            await model.open(try LocalFolder(picked: root.appending(path: "project")))
            #expect(model.error == nil)
            #expect(model.tree.map(\.path).sorted() == ["src", "src/a.swift"])
            #expect(model.mode == .file)   // a folder has no diff
            #expect(try await model.loadFile("src/a.swift").text == "let a = 1\n")
            #expect(LocalFolder.recents().first?.name == "project")
        }
    }

    @Test func missingFolderShowsAnError() async throws {
        try await withModel { model in
            let folder = try LocalFolder(picked: root.appending(path: "project"))
            try FileManager.default.removeItem(at: root.appending(path: "project"))
            await model.open(folder)
            #expect(model.error != nil && model.tree.isEmpty && !model.isLoading)
        }
    }

    @Test func signingOutKeepsTheFolderAndDraftsSurviveARejectedToken() async throws {
        try await withModel { model in
            await model.open(try LocalFolder(picked: root.appending(path: "project")))
            let local = Draft(source: model.source, branch: "", path: "src/a.swift", text: "b", base: "a", sha: "1")
            let github = Draft(source: "o/r", branch: "main", path: "a.swift", text: "b", base: "a", sha: "1")
            [local, github].forEach(model.drafts.save)

            model.signOut()   // what a 401 runs
            #expect(model.githubDrafts == [github])
            #expect(model.folder != nil && !model.tree.isEmpty)

            model.deleteGitHubDrafts()   // what the Sign Out button adds
            #expect(model.drafts.all == [local])
        }
    }
}
