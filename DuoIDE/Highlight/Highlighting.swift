import Foundation
import HighlightSwift

/// One highlight.js context for the whole app; it is slow to load.
let highlighter = Highlight()

/// Files above this stay plain text.
/// shortcut: HighlightSwift turns its HTML into an AttributedString on the main actor, so big files would stall scrolling; swap in a token-based highlighter if big files need colour.
let highlightLimit = 100_000

/// highlight.js alias for a path: the extension ("swift", "py", "ts"), or the bare name ("makefile", "dockerfile").
func highlightAlias(for path: String) -> String {
    let name = (path as NSString).lastPathComponent.lowercased()
    let ext = (name as NSString).pathExtension
    return ext.isEmpty ? name : ext
}

/// Splits code into display lines. A final newline ends the last line rather than starting an empty one.
func splitLines(_ text: AttributedString) -> [AttributedString] {
    var lines: [AttributedString] = []
    var start = text.startIndex
    var i = text.startIndex
    while i < text.endIndex {
        let next = text.characters.index(after: i)
        if text.characters[i].isNewline {
            lines.append(AttributedString(text[start..<i]))
            start = next
        }
        i = next
    }
    if start < text.endIndex || lines.isEmpty { lines.append(AttributedString(text[start..<text.endIndex])) }
    return lines
}

/// Xcode's theme re-keyed to the Specimen Vitrine palette (lilac keywords, sky types, amber strings, bone comments),
/// with no green or red: here those mean added and removed.
func codeColors(dark: Bool) -> HighlightColors {
    let xcode = dark ? HighlightColors.dark(.xcode) : .light(.xcode)
    let fix = dark
        ? ".hljs-keyword,.hljs-literal,.hljs-built_in{color:#C7A6F0}.hljs-type,.hljs-title,.hljs-title.class_{color:#8FC3E8}"
          + ".hljs-code,.hljs-string,.hljs-meta-string{color:#E5B567}.hljs-number{color:#E9C98A}.hljs-comment,.hljs-quote{color:#8C93A8}"
        : ".hljs-keyword,.hljs-literal,.hljs-built_in{color:#6B3A8C}.hljs-type,.hljs-title,.hljs-title.class_{color:#255A86}"
          + ".hljs-comment,.hljs-quote{color:#5D6C79}.hljs-code,.hljs-meta .hljs-string,.hljs-string{color:#8A5300}.hljs-number{color:#7A4E12}"
    return .custom(css: xcode.css + fix, background: xcode.background)
}
