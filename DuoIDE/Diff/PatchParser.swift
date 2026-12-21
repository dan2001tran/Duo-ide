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

    /// The same runs as 0-based rows of the new file, for `ChangeRail` beside the whole file.
    /// Removed lines have no row there, so each removal marks the row that now follows it.
    static func fileRows(_ lines: [DiffLine], lineCount: Int) -> (added: [Range<Int>], removed: [Range<Int>]) {
        var added: [Range<Int>] = [], removed: [Range<Int>] = []
        func mark(_ row: Int, _ runs: inout [Range<Int>]) {
            let row = min(max(row, 0), max(lineCount - 1, 0))
            if let last = runs.last, last.contains(row) || last.upperBound == row { runs[runs.count - 1] = last.lowerBound..<(row + 1) }
            else { runs.append(row..<(row + 1)) }
        }
        var next = 0   // 0-based new-file row the next line lands on
        for (i, line) in lines.enumerated() {
            switch line.kind {
            case .hunk: next = (lines[(i + 1)...].first { $0.newLine != nil }?.newLine ?? next + 1) - 1
            case .removed: mark(next, &removed)
            case .added, .context:
                if line.kind == .added { mark(next, &added) }
                next = (line.newLine ?? next) // newLine is 1-based, so this is the following row
            }
        }
        return (added, removed)
    }
}
