import Testing
@testable import DuoIDE

struct EditorDraftTests {
    let file = ["o/r", "main", "a.swift"]

    @Test func sameFileReusesDraft() {
        #expect(EditorView.action(open: file, draft: file, dirty: true) == .reuse)
        #expect(EditorView.action(open: file, draft: file, dirty: false) == .reuse)
    }

    @Test func otherFileAsksOnlyWhenDirty() {
        let other = ["o/r", "agent/x", "a.swift"]   // same path on another branch is another file
        #expect(EditorView.action(open: other, draft: file, dirty: true) == .ask)
        #expect(EditorView.action(open: other, draft: file, dirty: false) == .fetch)
        #expect(EditorView.action(open: file, draft: ["", "", ""], dirty: false) == .fetch)
    }
}
