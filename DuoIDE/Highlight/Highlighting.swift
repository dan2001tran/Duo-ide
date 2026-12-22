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

/// Xcode's theme re-keyed to the Liquid Glass palette (violet keywords, sky types, amber strings, slate comments),
/// with no green or red: here those mean added and removed.
func codeColors(dark: Bool) -> HighlightColors {
    let xcode = dark ? HighlightColors.dark(.xcode) : .light(.xcode)
    let fix = dark
        ? ".hljs-keyword,.hljs-literal,.hljs-built_in{color:#C9A8FF}.hljs-type,.hljs-title,.hljs-title.class_{color:#7DD0FF}"
          + ".hljs-code,.hljs-string,.hljs-meta-string{color:#FFC078}.hljs-number{color:#FFDB8A}.hljs-comment,.hljs-quote{color:#9AA8BF}"
        : ".hljs-keyword,.hljs-literal,.hljs-built_in{color:#6E35B0}.hljs-type,.hljs-title,.hljs-title.class_{color:#075E8F}"
          + ".hljs-comment,.hljs-quote{color:#526173}.hljs-code,.hljs-meta .hljs-string,.hljs-string{color:#8F4700}.hljs-number{color:#7A4B00}"
    return .custom(css: xcode.css + fix, background: xcode.background)
}
