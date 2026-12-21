import SwiftUI

/// Unified diff of one changed file, with a change rail to jump between hunks.
struct DiffView: View {
    let file: ChangedFile
    @AppStorage("wrapLines") private var wrap = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            if let previous = file.previousFilename {
                Label("\(previous) → \(file.filename)", systemImage: "arrow.right.doc.on.clipboard")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            if let patch = file.patch, !patch.isEmpty {
                PatchView(lines: PatchParser.parse(patch), wrap: wrap)
                    .id("\(file.filename)|\(typeSize)|\(wrap)")   // fresh row widths when any of these change
                    .toolbar { Toggle("Wrap lines", systemImage: "text.word.spacing", isOn: $wrap) }
            } else if file.status == "renamed" && file.additions + file.deletions == 0 {
                ContentUnavailableView("Renamed only", systemImage: "arrow.right.doc.on.clipboard",
                                       description: Text("The contents did not change."))
            } else {
                ContentUnavailableView("No diff to show", systemImage: "doc.questionmark",
                                       description: Text("The file is binary, or its diff is too large for GitHub to send."))
            }
        }
        .background(Color(.systemBackground))
    }
}

private struct PatchView: View {
    let lines: [DiffLine]
    let wrap: Bool
    // A horizontal scroll view proposes no width, so rows can't fill it; pin every row to the
    // viewport or the widest row measured so far, so the green and red bands line up.
    @State private var viewport: CGFloat = 0
    @State private var widest: CGFloat = 0

    var body: some View {
        let changed = PatchParser.changedRows(lines)
        // Pad numbers to the widest so the monospaced gutter lines up at every Dynamic Type size.
        let digits = String(lines.map { max($0.oldLine ?? 0, $0.newLine ?? 0) }.max() ?? 0).count
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                ScrollView(wrap ? .vertical : [.vertical, .horizontal]) {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(lines.indices, id: \.self) { i in
                            Row(line: lines[i], digits: digits, wrap: wrap)
                                .padding(.horizontal)
                                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widest = max(widest, $0) }
                                .frame(minWidth: wrap ? nil : max(viewport, widest), maxWidth: wrap ? .infinity : nil, alignment: .leading)
                                .background(Row.background(lines[i].kind))
                                .id(i)
                        }
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewport = $0 }
                ChangeRail(lineCount: lines.count, added: changed.added, removed: changed.removed) { row in
                    proxy.scrollTo(row, anchor: .center)
                }
            }
        }
        .font(.callout.monospaced())   // same size as the File view, so switching modes doesn't jump
    }
}

private struct Row: View {
    let line: DiffLine
    let digits: Int
    let wrap: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            if line.kind == .hunk {
                Text(line.text).foregroundStyle(.secondary).padding(.vertical, 4)
            } else {
                Group {
                    if typeSize.isAccessibilitySize {
                        Text(number(line.newLine ?? line.oldLine))   // one gutter leaves room for code; the +/- says which side
                    } else {
                        Text(number(line.oldLine))
                        Text(number(line.newLine))
                    }
                }
                .foregroundStyle(.secondary)
                .fixedSize()
                Text(marker + line.text)
                if line.noNewlineAtEnd {
                    Image(systemName: "return").foregroundStyle(.secondary)
                        .accessibilityLabel("No newline at end of file")
                }
            }
        }
        .lineLimit(wrap ? nil : 1)
        .fixedSize(horizontal: !wrap, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func number(_ n: Int?) -> String {
        let s = n.map(String.init) ?? ""
        return String(repeating: " ", count: digits - s.count) + s + " "
    }

    private var marker: String {
        switch line.kind {
        case .added: "+"
        case .removed: "-"
        default: " "
        }
    }

    static func background(_ kind: DiffLine.Kind) -> Color {
        switch kind {
        case .added: .green.opacity(0.18)
        case .removed: .red.opacity(0.18)
        case .hunk: Color(.secondarySystemBackground)
        case .context: .clear
        }
    }
}

#Preview {
    DiffView(file: ChangedFile(filename: "Sources/Login.swift", status: "renamed", additions: 2, deletions: 1,
                               patch: "@@ -1,3 +1,4 @@ struct Login\n let a = 1\n-let b = 2\n+let b = 3\n+let c = 4\n let d = 5\n\\ No newline at end of file",
                               previousFilename: "Sources/Auth.swift"))
}
