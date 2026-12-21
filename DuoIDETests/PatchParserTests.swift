import Foundation
import Testing
@testable import DuoIDE

private final class Token {}

private func changedFile(_ name: String) throws -> ChangedFile {
    let url = try #require(Bundle(for: Token.self).url(forResource: name, withExtension: "json"))
    return try GitHubClient.decoder.decode(ChangedFile.self, from: Data(contentsOf: url))
}

private func lines(_ name: String) throws -> [DiffLine] {
    PatchParser.parse(try #require(try changedFile(name).patch))
}

struct PatchParserTests {
    @Test func multiHunk() throws {
        let l = try lines("patch-multihunk")
        #expect(l.map(\.kind) == [.hunk, .context, .added, .context, .context,
                                  .hunk, .context, .removed, .added, .context, .context])
        #expect(l[2] == DiffLine(kind: .added, text: "import Observation", oldLine: nil, newLine: 2))
        #expect(l[3].text == "" && l[3].oldLine == 2 && l[3].newLine == 3)
        #expect(l[5].text == "@@ -20,4 +21,4 @@ struct App {")
        #expect(l[7] == DiffLine(kind: .removed, text: "        Text(\"hi\")", oldLine: 21, newLine: nil))
        #expect(l[8].newLine == 22)
        #expect(l[10].oldLine == 23 && l[10].newLine == 24)

        let rows = PatchParser.changedRows(l)
        #expect(rows.added == [2..<3, 8..<9])
        #expect(rows.removed == [7..<8])
    }

    @Test func noTrailingNewline() throws {
        let l = try lines("patch-no-newline")
        #expect(l.count == 3)
        #expect(l[1] == DiffLine(kind: .removed, text: "# Old", oldLine: 1, newLine: nil, noNewlineAtEnd: true))
        #expect(l[2] == DiffLine(kind: .added, text: "# New", oldLine: nil, newLine: 1, noNewlineAtEnd: true))
    }

    @Test func renamed() throws {
        let file = try changedFile("patch-renamed")
        #expect(file.previousFilename == "Sources/Auth.swift")
        let l = PatchParser.parse(try #require(file.patch))
        #expect(l.map(\.kind) == [.hunk, .context, .removed, .added, .context])
        #expect(l[2].oldLine == 6 && l[3].newLine == 6)
        #expect(l[4].oldLine == 7 && l[4].newLine == 7)
    }

    @Test func contiguousRowsMerge() {
        let l = PatchParser.parse("@@ -1,2 +1,3 @@\n+a\n+b\n x\n-y\n+z")
        #expect(PatchParser.changedRows(l).added == [1..<3, 5..<6])
    }

    @Test func fileRowsUseNewFileLines() {
        let l = PatchParser.parse("@@ -1,2 +1,3 @@\n+a\n+b\n x\n-y\n+z\n@@ -20,2 +21,1 @@\n q\n-gone")
        let rows = PatchParser.fileRows(l, lineCount: 21)
        #expect(rows.added == [0..<2, 3..<4])
        #expect(rows.removed == [3..<4, 20..<21])   // the last removal is past the end, so it clamps
    }
}
