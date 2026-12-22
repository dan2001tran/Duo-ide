import Foundation
import Testing
@testable import DuoIDE

@MainActor struct DraftStoreTests {
    let directory = URL.temporaryDirectory.appending(path: "drafts-\(UUID().uuidString)")

    func draft(_ path: String = "Sources/a.swift", branch: String = "main", text: String = "edited", base: String = "loaded") -> Draft {
        Draft(source: "o/r", branch: branch, path: path, text: text, base: base, sha: "s1")
    }
    func load(_ path: String = "Sources/a.swift", branch: String = "main") -> Draft? {
        DraftStore(directory: directory).draft(source: "o/r", branch: branch, path: path)
    }
    func files() throws -> [URL] { try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) }

    @Test func savedDraftLoadsInANewStore() {
        let long = String(repeating: "folder/", count: 200) + "é ü.swift"   // longer than a file name may be
        DraftStore(directory: directory).save(draft(long))
        #expect(load(long) == draft(long))
    }

    @Test func eachFileAndBranchKeepsItsOwnDraft() throws {
        let store = DraftStore(directory: directory)
        store.save(draft(text: "one"))
        store.save(draft(text: "two"))
        #expect(try files().count == 1)
        store.save(draft("b.swift"))
        store.save(draft(branch: "agent/x", text: "other branch"))
        #expect(load()?.text == "two")
        #expect(load(branch: "agent/x")?.text == "other branch")
        #expect(Set(store.drafts(source: "o/r", branch: "main").map(\.path)) == ["Sources/a.swift", "b.swift"])
    }

    @Test func textEqualToBaseIsNotADraft() throws {
        let store = DraftStore(directory: directory)
        store.save(draft())
        store.save(draft(text: "loaded"))
        #expect(store.drafts(source: "o/r", branch: "main").isEmpty)
        #expect(try files().isEmpty)
    }

    @Test func removeAndRemoveAllDropWaitingEdits() {
        let store = DraftStore(directory: directory)
        store.saveSoon(draft())
        store.remove(draft())
        store.flush()
        #expect(load() == nil)
        store.save(draft("b.swift"))
        store.saveSoon(draft())
        store.removeAll()
        store.flush()
        #expect(load() == nil && load("b.swift") == nil)
    }

    @Test func waitingEditsGoToTheFileTheyWereTypedIn() async throws {
        let store = DraftStore(directory: directory)
        store.saveSoon(draft(text: "in a"))
        store.saveSoon(draft("b.swift", text: "in b"))
        #expect(load()?.text == "in a")
        #expect(load("b.swift") == nil)
        try await Task.sleep(for: .seconds(1))
        #expect(load("b.swift")?.text == "in b")
    }

    @Test func corruptFileSurvives() throws {
        DraftStore(directory: directory).save(draft())
        let junk = Data("not json".utf8)
        try junk.write(to: files()[0])
        let store = DraftStore(directory: directory)
        #expect(store.unreadable.count == 1)
        #expect(try Data(contentsOf: files()[0]) == junk)
        store.save(draft())   // a new draft for the same file must not replace it either
        #expect(load() == draft())
        #expect(try files().contains { try Data(contentsOf: $0) == junk })
    }

    @Test func failedWriteIsReportedKeptAndRetried() throws {
        try Data().write(to: directory)   // a file where the folder should be
        let store = DraftStore(directory: directory)
        store.save(draft())
        #expect(store.writeError != nil)
        #expect(store.draft(source: "o/r", branch: "main", path: "Sources/a.swift") == draft())
        try FileManager.default.removeItem(at: directory)
        store.save(draft("b.swift"))
        #expect(store.writeError == nil)
        #expect(load() == draft())
    }
}
