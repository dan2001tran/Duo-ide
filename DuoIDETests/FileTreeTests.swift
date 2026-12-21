import Testing
@testable import DuoIDE

struct FileTreeTests {
    @Test func nestsFoldersFirstAndSorted() {
        let nodes = FileNode.tree(["README.md", "src/b.swift", "src/a/z.swift", "src/A10.swift", "src/a2.swift", "docs/x.md"])
        #expect(nodes.map(\.name) == ["docs", "src", "README.md"])
        let src = nodes[1]
        #expect(src.path == "src")
        #expect(src.children?.map(\.name) == ["a", "a2.swift", "A10.swift", "b.swift"])
        #expect(src.children?[0].children?.map(\.path) == ["src/a/z.swift"])
        #expect(nodes[2].children == nil)
    }

    @Test func emptyInput() {
        #expect(FileNode.tree([]).isEmpty)
    }
}
