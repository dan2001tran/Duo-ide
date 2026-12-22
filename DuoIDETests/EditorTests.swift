import SwiftUI
import Testing
import UIKit
@testable import DuoIDE

/// Runs the real editor in a window against the canned repo.
@MainActor @Suite(.serialized) struct EditorTests {
    let model = AppModel()
    let window: UIWindow

    init() async throws {
        model.client = GitHubClient(token: "fixtures", session: FixtureProtocol.session())
        model.repo = Repo(id: 1, name: "Hello-World", fullName: "tests/\(UUID().uuidString)", defaultBranch: "main")
        model.branch = "main"
        model.selectedPath = "Sources/main.swift"
        window = UIWindow(windowScene: try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        window.rootViewController = UIHostingController(rootView: EditorView().environment(model))
        window.isHidden = false
    }

    func textView(showing text: String) async throws -> UITextView {
        func find(_ view: UIView) -> UITextView? { view as? UITextView ?? view.subviews.lazy.compactMap(find).first }
        for _ in 0..<100 {
            if let found = find(window), found.text == text { return found }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw CancellationError()
    }

    func saved(_ path: String) -> String? {
        DraftStore().draft(source: model.repo!.fullName, branch: "main", path: path)?.text
    }

    func cleanUp() {
        for draft in model.drafts.drafts(source: model.repo!.fullName, branch: "main") { model.drafts.remove(draft) }
        window.isHidden = true
    }

    @Test func burstTypingKeepsEveryCharacterAndTheCursor() async throws {
        let view = try await textView(showing: "print(\"hello\")\n")
        view.becomeFirstResponder()
        view.selectedRange = NSRange(location: 14, length: 0)
        for character in "\nimport OSLog" { view.insertText(String(character)); await Task.yield() }
        try await Task.sleep(for: .seconds(1))
        #expect(view.text == "print(\"hello\")\nimport OSLog\n")
        #expect(view.selectedRange == NSRange(location: 27, length: 0))
        #expect(saved("Sources/main.swift") == "print(\"hello\")\nimport OSLog\n")
        cleanUp()
    }

    @Test func switchingFilesKeepsBothDrafts() async throws {
        let first = try await textView(showing: "print(\"hello\")\n")
        first.insertText("A")
        let edited = first.text!
        model.selectedPath = "README.md"   // before the half second is up
        let readme = "# Hello-World\n\nA fixture repo for Duo IDE.\n"
        let second = try await textView(showing: readme)
        #expect(saved("Sources/main.swift") == edited)
        #expect(saved("README.md") == nil)
        second.insertText("B")
        model.client = nil   // a draft must open without GitHub
        model.selectedPath = "Sources/main.swift"
        _ = try await textView(showing: edited)
        #expect(saved("README.md")?.contains("B") == true)
        cleanUp()
    }
}
