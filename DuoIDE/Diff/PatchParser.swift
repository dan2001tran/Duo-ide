import Foundation

/// One row of a unified diff. Line numbers are 1-based; `oldLine` is nil for added rows,
/// `newLine` nil for removed rows, both nil for hunk headers.
struct DiffLine: Hashable, Sendable {
    enum Kind: Sendable { case hunk, context, added, removed }
    let kind: Kind
    let text: String              // without the leading " ", "+" or "-"; the whole "@@ … @@" line for hunks
    let oldLine: Int?
    let newLine: Int?
    var noNewlineAtEnd = false    // followed by "\ No newline at end of file"
}

/// Parses GitHub's `patch` field (hunks only, no ---/+++ file headers) into rows.
enum PatchParser {
    static func parse(_ patch: String) -> [DiffLine] {
        var lines: [DiffLine] = []
        var old = 0, new = 0
        for raw in patch.split(separator: "\n", omittingEmptySubsequences: false) {
            let raw = raw.hasSuffix("\r") ? raw.dropLast() : raw
            guard let first = raw.first else { continue }   // trailing newline at the end of the patch
            let text = String(raw.dropFirst())
            switch first {
            case "@":
                (old, new) = hunkStarts(raw)
                lines.append(DiffLine(kind: .hunk, text: String(raw), oldLine: nil, newLine: nil))
            case "+":
                lines.append(DiffLine(kind: .added, text: text, oldLine: nil, newLine: new)); new += 1
            case "-":
                lines.append(DiffLine(kind: .removed, text: text, oldLine: old, newLine: nil)); old += 1
            case "\\":
                if !lines.isEmpty { lines[lines.count - 1].noNewlineAtEnd = true }
            default:
                lines.append(DiffLine(kind: .context, text: text, oldLine: old, newLine: new)); old += 1; new += 1
            }
        }
        return lines
    }

    /// "@@ -12,7 +12,8 @@ func x()" → (12, 12). A count-less "-1" means one line starting at 1.
    private static func hunkStarts(_ header: Substring) -> (Int, Int) {
        func start(after sign: Character) -> Int {
            guard let token = header.split(separator: " ").first(where: { $0.first == sign }) else { return 0 }
            return Int(token.dropFirst().prefix { $0 != "," }) ?? 0
        }
        return (start(after: "-"), start(after: "+"))
    }

    /// Row-index ranges of consecutive added and removed rows, for `ChangeRail`.
    static func changedRows(_ lines: [DiffLine]) -> (added: [Range<Int>], removed: [Range<Int>]) {
        func runs(_ kind: DiffLine.Kind) -> [Range<Int>] {
            var result: [Range<Int>] = []
            for (i, line) in lines.enumerated() where line.kind == kind {
                if let last = result.last, last.upperBound == i { result[result.count - 1] = last.lowerBound..<(i + 1) }
                else { result.append(i..<(i + 1)) }
            }
            return result
        }
        return (runs(.added), runs(.removed))
    }
}
