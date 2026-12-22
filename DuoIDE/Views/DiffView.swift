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
                PatchView(lines: PatchParser.parse(patch), wrap: wrap, language: file.filename)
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
        .background(Theme.felt)
    }
}

private struct PatchView: View {
    let lines: [DiffLine]
    let wrap: Bool
    let language: String
    // Each lid scrolls its own rows sideways and keeps its four edges; rows are pinned to the lid's
    // width or the widest row in it, so the green and red bands line up.
    @State private var viewport: CGFloat = 0
    @State private var widest: [Int: CGFloat] = [:]
    /// Each lid's vertical span in the scroll view's visible space; the lid under the middle of the screen has focus and the others dim.
    /// Lid ids are negative; rows are jumped to by `jumpID`.
    @State private var lidSpans: [Int: ClosedRange<CGFloat>] = [:]
    @State private var viewportHeight: CGFloat = 0
    /// Row the rail asked for in a lid that isn't laid out yet; the lid centres it once it has a position.
    @State private var pendingRow: Int?
    /// Syntax-coloured code per row, filled in once highlighting finishes; plain text until then.
    @State private var coloured: [Int: AttributedString] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    private let inset: CGFloat = 12

    var body: some View {
        let changed = PatchParser.changedRows(lines)
        let hunks = Self.hunks(lines)
        // Pad numbers to the widest so the monospaced gutter lines up at every Dynamic Type size.
        let digits = String(lines.map { max($0.oldLine ?? 0, $0.newLine ?? 0) }.max() ?? 0).count
        // The lid under the middle of the screen, or the nearest one when the middle falls in a gap.
        let mid = viewportHeight / 2
        let focused = lidSpans.min { distance($0.value, mid) < distance($1.value, mid) }?.key
        let lidWidth = max(viewport - 2 * inset, 0)
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(hunks.indices.map { -($0 + 1) }, id: \.self) { id in
                            let h = -id - 1
                            Specimen(number: h + 1, lines: lines, range: hunks[h], wrap: wrap,
                                     lifted: focused == nil || focused == id || hunks.count == 1) { i in
                                Row(line: lines[i], code: coloured[i], digits: digits, wrap: wrap)
                                    .padding(.horizontal, inset)
                                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { widest[id] = max(widest[id] ?? 0, $0) }
                                    .frame(minWidth: wrap ? nil : max(lidWidth, widest[id] ?? 0), maxWidth: wrap ? .infinity : nil, alignment: .leading)
                                    .background(Row.background(lines[i].kind))
                            }
                            .frame(width: lidWidth > 0 ? lidWidth : nil)
                            .contentShape(.rect)
                            // Tapping a lid brings it to the middle, which is what gives it focus: one source of truth.
                            .onTapGesture { withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(id, anchor: .center) } }
                            .accessibilityAction(named: "Focus") { proxy.scrollTo(id, anchor: .center) }
                            .onGeometryChange(for: ClosedRange<CGFloat>.self) {
                                let f = $0.frame(in: .scrollView)
                                return f.minY...max(f.minY, f.maxY)
                            } action: {
                                lidSpans[id] = $0
                                if let row = pendingRow, hunks[h].contains(row) {
                                    pendingRow = nil
                                    proxy.scrollTo(jumpID(row), anchor: .center)
                                }
                            }
                            .onDisappear { lidSpans[id] = nil }
                        }
                    }
                    .padding(inset)
                    .padding(.bottom, viewportHeight / 2)   // room for the last lid to reach the middle and take focus
                }
                .animation(reduceMotion ? nil : .smooth(duration: 0.25), value: focused)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { viewport = $0.width; viewportHeight = $0.height }
                ChangeRail(lineCount: lines.count, added: changed.added, removed: changed.removed) { row in
                    guard let h = hunks.firstIndex(where: { $0.contains(row) }) else { return }
                    // Lids are the lazy children, so a row can only be found once its lid is loaded.
                    if lidSpans[-(h + 1)] != nil {
                        pendingRow = nil
                        proxy.scrollTo(jumpID(row), anchor: .center)
                    } else {
                        pendingRow = row
                        proxy.scrollTo(-(h + 1), anchor: .top)
                    }
                }
            }
        }
        .font(.callout.monospaced())   // same size as the File view, so switching modes doesn't jump
        .background(Theme.felt)
        .task(id: colorScheme) { await highlight() }
    }

    /// Colours the patch's code as one text so tokens that span lines stay right, then hands each row its line.
    private func highlight() async {
        let rows = lines.indices.filter { lines[$0].kind != .hunk }
        let text = rows.map { lines[$0].text }.joined(separator: "\n")
        guard text.utf8.count <= highlightLimit,
              let code = try? await highlighter.attributedText(text, language: highlightAlias(for: language),
                                                               colors: codeColors(dark: colorScheme == .dark)) else { return }
        let split = await Task.detached { splitLines(code) }.value
        guard !Task.isCancelled, split.count == rows.count else { return }
        coloured = Dictionary(uniqueKeysWithValues: zip(rows, split))
    }

    private func distance(_ span: ClosedRange<CGFloat>, _ y: CGFloat) -> CGFloat {
        span.contains(y) ? 0 : min(abs(span.lowerBound - y), abs(span.upperBound - y))
    }

    /// Row ranges per hunk; each starts at its "@@" header (rows before the first header form their own hunk).
    static func hunks(_ lines: [DiffLine]) -> [Range<Int>] {
        var starts = lines.indices.filter { lines[$0].kind == .hunk }
        if starts.first != 0 { starts.insert(0, at: 0) }
        return starts.indices.map { starts[$0]..<(starts.indices.contains($0 + 1) ? starts[$0 + 1] : lines.count) }
    }
}

/// What the rail scrolls to for a row; a string so it can't match the rows' own `ForEach` ids inside the sideways scroller.
private func jumpID(_ row: Int) -> String { "row \(row)" }

/// One hunk on its lid: an accession tag (number, ranges, counts), then its rows. Dims when another lid has focus.
private struct Specimen<RowView: View>: View {
    let number: Int
    let lines: [DiffLine]
    let range: Range<Int>
    let wrap: Bool
    let lifted: Bool
    @ViewBuilder let row: (Int) -> RowView
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let header = lines[range.lowerBound].kind == .hunk ? range.lowerBound : nil
        let body = header.map { ($0 + 1)..<range.upperBound } ?? range
        let added = body.filter { lines[$0].kind == .added }.count
        let removed = body.filter { lines[$0].kind == .removed }.count
        let dark = colorScheme == .dark
        VStack(alignment: .leading, spacing: 0) {
            tag(header.map { lines[$0].text } ?? "", added: added, removed: removed)
                .id(header.map(jumpID) ?? "tag \(number)")   // the rail can land on the header row
            Rectangle().fill(Theme.hairline).frame(height: 1)
            if wrap {
                // No ScrollView here: one with no axes would collapse to 10pt in the lazy stack.
                VStack(alignment: .leading, spacing: 0) { ForEach(body, id: \.self) { row($0).id(jumpID($0)) } }
            } else {
                ScrollView(.horizontal) {
                    VStack(alignment: .leading, spacing: 0) { ForEach(body, id: \.self) { row($0) } }
                }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                // Jump targets sit outside the sideways scroller, so a jump can't move it. Unwrapped rows are one line each, so equal shares line up.
                .background { VStack(spacing: 0) { ForEach(body, id: \.self) { Color.clear.id(jumpID($0)) } } }
            }
            Spacer().frame(height: 6)
        }
        .background(lifted ? Theme.lid : Theme.lidDimmed, in: .rect(cornerRadius: 14))
        .overlay {
            // The glass top: a bright edge that fades down the lid, over the hairline. Only the focused lid catches it.
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(LinearGradient(colors: [Theme.glint.opacity(lifted ? 1 : 0), .clear], startPoint: .top, endPoint: .center))
        }
        .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.hairline) }
        .clipShape(.rect(cornerRadius: 14))
        // Dark felt swallows a light shadow, so dark mode casts a deeper, wider one.
        .shadow(color: .black.opacity(lifted ? (dark ? 0.6 : 0.22) : 0), radius: dark ? 24 : 14, y: dark ? 12 : 8)
        .opacity(lifted ? 1 : 0.55)
    }

    private func tag(_ header: String, added: Int, removed: Int) -> some View {
        // "@@ -11,15 +11,17 @@ struct LoginService" → ranges "−11,15 +11,17" and context "struct LoginService"
        let parts = header.components(separatedBy: "@@").map { $0.trimmingCharacters(in: .whitespaces) }
        let ranges = parts.count > 1 ? parts[1].replacingOccurrences(of: "-", with: "−") : ""
        let context = parts.count > 2 ? parts[2] : ""
        let badge = HStack(spacing: 10) {
            Text("Nº \(number)")
                .font(.caption.monospacedDigit().weight(.bold))
                .foregroundStyle(Theme.onBrass)
                .padding(.horizontal, 7).padding(.vertical, 2)
                .background(Theme.brass, in: .rect(cornerRadius: 4))
            // Counts sit right after the number, the part of the tag that matters most.
            if added > 0 { Text("+\(added)").foregroundStyle(Theme.addedInk) }
            if removed > 0 { Text("−\(removed)").foregroundStyle(Theme.removedInk) }
        }
        .fixedSize()
        let where_ = HStack(spacing: 10) {
            Text(ranges).foregroundStyle(.secondary).fixedSize()
            if !context.isEmpty { Text(context).lineLimit(1) }
        }
        // One line when it fits; at large text sizes the ranges drop under the number instead of squeezing it.
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { badge; where_; Spacer(minLength: 0) }
            VStack(alignment: .leading, spacing: 4) { badge; where_ }
        }
        .font(.footnote.monospaced())
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.tag)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Change \(number), \(context), \(added) added, \(removed) removed")
        .accessibilityAddTraits(.isHeader)
    }
}

private struct Row: View {
    let line: DiffLine
    var code: AttributedString?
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
                Text(marker).foregroundStyle(.secondary)
                Text(code ?? AttributedString(line.text))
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
        case .added: .green.opacity(0.16)
        case .removed: .red.opacity(0.16)
        case .hunk: Theme.tag
        case .context: .clear
        }
    }
}

#Preview {
    DiffView(file: ChangedFile(filename: "Sources/Login.swift", status: "renamed", additions: 2, deletions: 1,
                               patch: "@@ -1,3 +1,4 @@ struct Login\n let a = 1\n-let b = 2\n+let b = 3\n+let c = 4\n let d = 5\n\\ No newline at end of file",
                               previousFilename: "Sources/Auth.swift"))
}
