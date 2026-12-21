import SwiftUI

/// Read-only view of `model.selectedPath` on the current branch, with line numbers and syntax colours.
struct CodeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("wrapLines") private var wrap = false
    @State private var file: Result<FileContent, any Error>?
    @State private var text: String?
    @State private var lines: [AttributedString]?
    @State private var attempt = 0
    @State private var loads = 0  // bumps on each successful load so highlighting reruns

    var body: some View {
        content
            .task(id: [model.branch, model.selectedPath, String(attempt)]) { await load() }
            .task(id: [loads, colorScheme == .dark ? 1 : 0]) { await highlight() }
    }

    @ViewBuilder private var content: some View {
        switch file {
        case _ where model.selectedPath == nil:
            ContentUnavailableView("No file open", systemImage: "doc.text", description: Text("Choose a file from the tree."))
        case nil:
            ProgressView()
        case .failure(let error):
            ContentUnavailableView {
                Label("Couldn't load file", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.localizedDescription)
            } actions: {
                Button("Retry") { attempt += 1 }
            }
        case .success(let f) where f.encoding == "none":
            ContentUnavailableView(
                "File too large", systemImage: "doc.badge.ellipsis",
                description: Text("This file is \(f.size.formatted(.byteCount(style: .file))). Files over 1 MB can't be shown."))
        case .success where text == nil:
            ContentUnavailableView("Binary file", systemImage: "doc.zipper", description: Text("This file isn't text, so it can't be shown."))
        case .success:
            if let lines { code(lines) } else { ProgressView() }
        }
    }

    private func code(_ lines: [AttributedString]) -> some View {
        let digits = String(lines.count).count
        let rows = model.selectedPath.flatMap { model.change(for: $0)?.patch }
            .map { PatchParser.fileRows(PatchParser.parse($0), lineCount: lines.count) }
        return ScrollViewReader { proxy in HStack(spacing: 0) {
            ScrollView(wrap ? .vertical : [.vertical, .horizontal]) {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(lines.indices, id: \.self) { i in
                        HStack(alignment: .firstTextBaseline) {
                            // Monospaced digits padded to the widest number keep the column even at any type size.
                            Text(String(repeating: " ", count: digits - String(i + 1).count) + String(i + 1))
                                .foregroundStyle(.secondary)
                                .fixedSize()   // a lazy stack can propose less than a long line needs; never squeeze the gutter
                                .accessibilityHidden(true)
                            Text(lines[i].characters.isEmpty ? " " : lines[i])
                                .fixedSize(horizontal: !wrap, vertical: false)
                                .frame(maxWidth: wrap ? .infinity : nil, alignment: .leading)
                        }
                        .id(i)
                    }
                }
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .padding()
            }
            .background(Color(.systemBackground))
            if let rows {
                ChangeRail(lineCount: lines.count, added: rows.added, removed: rows.removed) { proxy.scrollTo($0, anchor: .center) }
            }
        } }
        .toolbar {
            Toggle("Wrap lines", systemImage: "text.word.spacing", isOn: $wrap)
        }
    }

    private func load() async {
        file = nil; text = nil; lines = nil
        guard let path = model.selectedPath else { return }
        do {
            let f = try await model.loadFile(path)
            guard !Task.isCancelled else { return }
            text = f.text
            file = .success(f)
            loads += 1
        } catch {
            if !Task.isCancelled { file = .failure(error) }
        }
    }

    private func highlight() async {
        guard let text, case .success(let f) = file else { return }
        var code = AttributedString(text)
        if text.utf8.count <= highlightLimit,
           let coloured = try? await highlighter.attributedText(
            text, language: highlightAlias(for: f.path), colors: colorScheme == .dark ? .dark(.xcode) : .light(.xcode)) {
            code = coloured
        }
        let split = await Task.detached { splitLines(code) }.value
        if !Task.isCancelled { lines = split }
    }
}
