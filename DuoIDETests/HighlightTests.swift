import Foundation
import Testing
@testable import DuoIDE

struct HighlightTests {
    private func split(_ s: String) -> [String] { splitLines(AttributedString(s)).map { String($0.characters) } }

    @Test func splitsLines() {
        #expect(split("a\nb\r\n\nc") == ["a", "b", "", "c"])
        #expect(split("a\n") == ["a"])
        #expect(split("") == [""])
        #expect(split("\n") == [""])
    }

    @Test func aliasFromPath() {
        #expect(highlightAlias(for: "Sources/App/Main.Swift") == "swift")
        #expect(highlightAlias(for: "Makefile") == "makefile")
    }

    @Test func highlightsSwiftWithColour() async throws {
        let out = try await highlighter.attributedText("let x = 1", language: "swift")
        #expect(String(out.characters) == "let x = 1")
        #expect(out.runs.count > 1)
    }
}
