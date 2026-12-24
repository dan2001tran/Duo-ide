import Foundation
import Testing
@testable import DuoIDE

/// Each test gets its own temp directory holding "project", the picked folder, and room beside it for escapes.
final class LocalFolderTests {
    private let fm = FileManager.default
    private let base: URL
    private let root: URL
    private let folder: LocalFolder

    init() throws {
        base = fm.temporaryDirectory.appending(path: UUID().uuidString)
        root = base.appending(path: "project")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        folder = try LocalFolder(picked: root)
    }

    deinit { try? fm.removeItem(at: base) }

    private func put(_ path: String, _ data: Data = Data("x".utf8)) throws {
        let url = base.appending(path: path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
    }

    private func link(_ path: String, to target: String) throws {
        try fm.createSymbolicLink(atPath: base.appending(path: path).path, withDestinationPath: target)
    }

    private func isOutside(_ error: any Error) -> Bool { if case LocalFolderError.outside = error { true } else { false } }
    private func isConflict(_ error: any Error) -> Bool { if case APIError.conflict = error { true } else { false } }
    private func isMissing(_ error: any Error) -> Bool { if case LocalFolderError.missing = error { true } else { false } }

    @Test func treeListsAndSkips() async throws {
        for path in ["README.md", ".gitignore", "src/a b/é.swift", "src/node_modules/x.js", ".git/HEAD", "src/.DS_Store", ".far.txt.icloud"] {
            try put("project/" + path)
        }
        try fm.createDirectory(at: root.appending(path: "empty"), withIntermediateDirectories: true)
        let tree = try await folder.tree()
        #expect(!tree.truncated)
        #expect(Set(tree.tree.filter { $0.type == "blob" }.map(\.path)) == ["README.md", ".gitignore", "src/a b/é.swift", "far.txt"])
        #expect(Set(tree.tree.filter { $0.type == "tree" }.map(\.path)) == ["src", "src/a b", "empty"])
        #expect(tree.tree.count == 7)
    }

    @Test func treeReportsTruncation() async throws {
        for i in 0..<3 { try put("project/\(i)") }
        let cut = try await folder.tree(limit: 2)
        #expect(cut.truncated && cut.tree.count == 2)
        #expect(try await !folder.tree(limit: 3).truncated)
    }

    @Test func treeSurvivesUnreadableSubfolder() async throws {
        try put("project/locked/a"); try put("project/z")
        let locked = root.appending(path: "locked").path
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: locked)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: locked) }
        #expect(try await Set(folder.tree().tree.map(\.path)) == ["locked", "z"])
    }

    @Test func linksStayInside() async throws {
        try put("secret/key"); try put("project/AGENTS.md")
        try link("project/CLAUDE.md", to: "AGENTS.md")
        try link("project/loop", to: ".")
        try link("project/out", to: "../secret")
        try link("project/key", to: "../secret/key")
        try link("project/dangling", to: "../secret/none")
        #expect(try await Set(folder.tree().tree.map(\.path)) == ["AGENTS.md", "CLAUDE.md"])
        for path in ["out/key", "key", "out/new"] {
            await #expect { try await self.folder.read(path) } throws: { self.isOutside($0) }
            await #expect { try await self.folder.write(path, text: "", expecting: "") } throws: { self.isOutside($0) }
        }

        // Saving through an inside link changes the file it points to and keeps the link.
        let file = try await folder.read("CLAUDE.md")
        _ = try await folder.write("CLAUDE.md", text: "new", expecting: file.sha)
        #expect(try await folder.read("AGENTS.md").text == "new")
        #expect(try fm.destinationOfSymbolicLink(atPath: root.appending(path: "CLAUDE.md").path) == "AGENTS.md")
    }

    @Test func rejectsPathsOutside() async throws {
        try put("secret"); try put("project-2/a"); try put("project/src/a")
        for path in ["../secret", "src/../../secret", "../project-2/a", "../none"] {
            await #expect { try await self.folder.read(path) } throws: { self.isOutside($0) }
            await #expect { try await self.folder.write(path, text: "", expecting: "") } throws: { self.isOutside($0) }
        }
        #expect(try await folder.read("src/../src/a").text == "x")
    }

    @Test func readsTextBinaryAndTooLarge() async throws {
        try put("project/a.txt", Data("héllo\r\n".utf8))
        try put("project/bin", Data([0xFF, 0xFE, 0x00]))
        try put("project/limit", Data(count: 1 << 20))
        try put("project/big", Data(count: 1 << 20 + 1))
        let text = try await folder.read("a.txt")
        #expect(text.text == "héllo\r\n" && text.path == "a.txt" && text.size == 8 && text.sha.count == 64)
        let binary = try await folder.read("bin")
        #expect(binary.encoding == "base64" && binary.text == nil && binary.data?.count == 3)
        #expect(try await folder.read("limit").encoding == "base64")
        let big = try await folder.read("big")
        #expect(big.encoding == "none" && big.content == "" && big.size == 1 << 20 + 1)
        await #expect(throws: CocoaError.self) { try await self.folder.read("none") }
        try fm.createDirectory(at: root.appending(path: "dir"), withIntermediateDirectories: true)
        await #expect(throws: LocalFolderError.self) { try await self.folder.read("dir") }
    }

    @Test func writesRoundTrip() async throws {
        try put("project/run.sh")
        let path = root.appending(path: "run.sh").path
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
        let first = try await folder.read("run.sh").sha
        let second = try await folder.write("run.sh", text: "écho", expecting: first)
        let file = try await folder.read("run.sh")
        #expect(file.text == "écho" && file.sha == second && second != first)
        #expect(try fm.attributesOfItem(atPath: path)[.posixPermissions] as? Int == 0o755)
        _ = try await folder.write("run.sh", text: "again", expecting: second)
        #expect(try fm.contentsOfDirectory(atPath: root.path) == ["run.sh"])
    }

    @Test func refusesToSaveOverAChange() async throws {
        try put("project/d/a")
        let sha = try await folder.read("d/a").sha
        try put("project/d/a", Data("theirs".utf8))
        await #expect { try await self.folder.write("d/a", text: "mine", expecting: sha) } throws: { self.isConflict($0) }
        #expect(try await folder.read("d/a").text == "theirs")
        for gone in ["d/a", "d"] {
            try fm.removeItem(at: root.appending(path: gone))
            await #expect { try await self.folder.write("d/a", text: "mine", expecting: sha) } throws: { self.isConflict($0) }
        }
        #expect(try fm.contentsOfDirectory(atPath: root.path).isEmpty)
    }

    @Test func missingFolderIsAnErrorNotEmpty() async throws {
        try fm.removeItem(at: root)
        await #expect { try await self.folder.tree() } throws: { self.isMissing($0) }
        await #expect { try await self.folder.refreshed() } throws: { self.isMissing($0) }
        await #expect { try await self.folder.write("a", text: "", expecting: "") } throws: { self.isMissing($0) }
    }

    @Test func closedFolderIsLapsedNotEmpty() async throws {
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: root.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path) }
        await #expect { try await self.folder.tree() } throws: { if case LocalFolderError.accessLapsed = $0 { true } else { false } }
    }

    @Test func recentsKeepOneEntryPerFolder() async throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        try put("other/a"); try put("project/a")
        #expect(LocalFolder.recents(in: defaults).isEmpty)

        try LocalFolder.remember(folder, in: defaults)
        let other = try LocalFolder.remember(LocalFolder(picked: base.appending(path: "other")), in: defaults)
        #expect(LocalFolder.recents(in: defaults) == [other, folder])

        let again = try LocalFolder.remember(LocalFolder(picked: root), in: defaults)
        #expect(again.id == folder.id)
        #expect(LocalFolder.recents(in: defaults).map(\.id) == [folder.id, other.id])

        // A rename keeps the entry, under its new name.
        try fm.moveItem(at: root, to: base.appending(path: "renamed"))
        let stored = try #require(LocalFolder.recents(in: defaults).first)
        try LocalFolder.remember(await stored.refreshed(), in: defaults)
        let list = LocalFolder.recents(in: defaults)
        #expect(list.map(\.name) == ["renamed", "other"] && list[0].id == folder.id)
        #expect(try await list[0].read("a").text == "x")
    }
}
