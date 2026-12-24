import SwiftUI

/// Sidebar: the branch's files as a collapsible tree; repo, branch and "Changed only" sit in a toolbar menu.
struct FileTreeView: View {
    var closed = true
    @Environment(AppModel.self) private var model
    @State private var onlyChanges = false
    private var changedOnly: Bool { onlyChanges && model.folder == nil }   // a folder has nothing to compare with
    @State private var expanded: Set<String> = []

    var body: some View {
        // shortcut: rebuilds the tree on every render, cache it in AppModel if huge repos feel slow
        let listed = changedOnly ? model.changes.map(\.filename) : model.tree.filter { $0.type == "blob" }.map(\.path)
        let drafts = Set(model.drafts.drafts(source: model.source, branch: model.branch ?? "").map(\.path))
        // A draft always has a row, even when its file is unchanged or gone; without a tree, loading and errors show instead.
        let paths = model.tree.isEmpty ? listed : listed + drafts.subtracting(listed)
        let nodes = FileNode.tree(paths)
        List(selection: Binding(get: { model.selectedPath }, set: { path in
            // The list can still select a folder row despite selectionDisabled; only files may open.
            if path.map(paths.contains) ?? true { model.selectedPath = path }
        })) {
            if let notice {
                Label(notice, systemImage: "exclamationmark.triangle").font(.footnote).listRowBackground(Color.clear)
            }
            if nodes.isEmpty {
                state.frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(nodes) { TreeRow(node: $0, expanded: $expanded) { row($0, drafts: drafts) } }
                        // Closed, the list draws opaque cards; let the wash through. Open, the system sidebar is already clear.
                        .listRowBackground(closed ? Theme.lidDimmed : nil)
                } header: {
                    if !model.changes.isEmpty || !drafts.isEmpty { summary(drafts: drafts.count) }
                } footer: {
                    if model.treeTruncated && !changedOnly { Text(model.folder == nil ? "GitHub truncated this tree; some files are missing." : "This folder is very large; some files are missing.") }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(closed ? .clear : Theme.lid)   // the system sidebar glass alone turns grey in dark mode
        .refreshable { await model.reload() }
        .navigationTitle(model.folder?.name ?? model.repo?.name ?? "Repositories")
        .navigationSubtitle(model.folder == nil ? model.branch ?? "" : "Local folder")
        .toolbar {
            // Repo, branch and filter live in one menu so the tree starts at the top of the narrow sidebar.
            Menu {
                if !model.repos.isEmpty { repoPicker }
                Menu("Open Folder", systemImage: "folder") { FolderMenuItems() }
                if model.repo != nil {
                    Picker("Branch", selection: Binding(get: { model.branch }, set: { branch in
                        if let branch { Task { await model.open(branch: branch) } }
                    })) {
                        ForEach(model.branches) { Text($0.name).tag(Optional($0.name)) }
                    }
                    .pickerStyle(.menu)
                    Toggle("Changed only", isOn: $onlyChanges)
                }
            } label: {
                Label("Repository, folder, branch and filter", systemImage: changedOnly ? "line.3.horizontal.decrease.circle.fill"
                                                                                : "line.3.horizontal.decrease.circle")
            }
        }
    }

    private var repoPicker: some View {
        Picker("Repository", selection: Binding(get: { model.repo }, set: { repo in
            if let repo { Task { await model.open(repo) } }
        })) {
            if model.repo == nil { Text("Choose…").tag(Repo?.none) }
            ForEach(model.repos) { Text($0.fullName).tag(Optional($0)) }
        }
        .pickerStyle(.menu)
    }

    /// Drafts that are not safely on disk, or were and can't be read.
    private var notice: String? {
        if let error = model.drafts.writeError { return "Some edits aren't saved on this phone. \(error)" }
        let count = model.drafts.unreadable.count
        return count == 0 ? nil : "\(count) saved \(count == 1 ? "draft" : "drafts") can't be read. Nothing was deleted."
    }

    /// "4 changed  +86 −4  2 drafts": how much the agent touched on this branch, and what isn't committed yet.
    private func summary(drafts: Int) -> some View {
        let added = model.changes.reduce(0) { $0 + $1.additions }, removed = model.changes.reduce(0) { $0 + $1.deletions }
        let draftCount = drafts == 0 ? nil : "\(drafts) \(drafts == 1 ? "draft" : "drafts")"
        let changeCount = model.changes.isEmpty ? nil : "\(model.changes.count) files changed, \(added) lines added, \(removed) removed"
        let changes = model.changes.isEmpty ? nil : HStack(spacing: 6) {
            Text("\(model.changes.count) changed").foregroundStyle(Theme.accent)
            Text("+\(added)").foregroundStyle(Theme.addedInk)
            Text("−\(removed)").foregroundStyle(Theme.removedInk)
        }
        let draftText = draftCount.map { Text($0).foregroundStyle(Theme.accent) }
        return ViewThatFits(in: .horizontal) {   // two lines at large text sizes
            HStack(spacing: 6) { changes; draftText }
            VStack(alignment: .leading) { changes; draftText }
        }
        .font(.footnote.monospacedDigit().weight(.semibold))
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([changeCount, draftCount].compactMap { $0 }.joined(separator: ", "))
    }

    private func row(_ node: FileNode, drafts: Set<String>) -> some View {
        let change = node.children == nil ? model.change(for: node.path) : nil
        let hasDraft = node.children == nil && drafts.contains(node.path)
        // A folder takes the accent mark when anything inside it changed or has a draft, so collapsed folders still lead to the work.
        let touched = change != nil || (node.children != nil && (model.changes.map(\.filename) + drafts).contains { $0.hasPrefix(node.path + "/") })
        return HStack {
            Label {
                Text(node.name)
            } icon: {
                Image(systemName: node.children == nil ? "doc" : "folder")
                    // The accent marks a file the agent touched; untouched files stay quiet.
                    .foregroundStyle(touched ? AnyShapeStyle(Theme.accent) : AnyShapeStyle(.secondary))
                    .symbolVariant(touched ? .fill : .none)
            }
            .lineLimit(1)
            if change != nil || hasDraft { Spacer() }
            if hasDraft {
                Image(systemName: "pencil").foregroundStyle(Theme.accent).accessibilityLabel("Has a draft")
            }
            if let change {
                HStack(spacing: 4) {
                    Text("+\(change.additions)").foregroundStyle(Theme.addedInk)
                    Text("−\(change.deletions)").foregroundStyle(Theme.removedInk)
                }
                .font(.caption.monospacedDigit())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(change.additions) added, \(change.deletions) removed")
            }
        }
    }

    @ViewBuilder private var state: some View {
        if model.isLoading {
            ProgressView()
        } else if let error = model.error {
            ContentUnavailableView {
                Label("Couldn't load", systemImage: "exclamationmark.triangle")
            } description: {
                Text(error)
            } actions: {
                Button("Retry") { Task { await retry() } }
                if model.folder != nil { Button("Choose Folder…") { model.isPickingFolder = true } }
            }
        } else if model.folder != nil {
            ContentUnavailableView("Empty folder", systemImage: "tray")
        } else if model.repo == nil {
            ContentUnavailableView {
                Label(model.repos.isEmpty ? "No repositories" : "Choose a repository", systemImage: "folder")
            } actions: {
                if !model.repos.isEmpty { repoPicker }
            }
        } else if changedOnly {
            ContentUnavailableView("No changes", systemImage: "checkmark",
                                   description: Text("This branch matches the default branch."))
        } else {
            ContentUnavailableView("Empty repository", systemImage: "tray")
        }
    }

    private func retry() async {
        if model.folder != nil { await model.reload() }
        else if let branch = model.branch { await model.open(branch: branch) }
        else if let repo = model.repo { await model.open(repo) }
        else { await model.loadRepos() }
    }
}

/// A file, or a folder that expands from anywhere on its row. OutlineGroup only expands from the arrow.
private struct TreeRow<Label: View>: View {
    let node: FileNode
    @Binding var expanded: Set<String>
    let label: (FileNode) -> Label

    var body: some View {
        if let children = node.children {
            DisclosureGroup(isExpanded: isExpanded) {
                ForEach(children) { TreeRow(node: $0, expanded: $expanded, label: label) }
            } label: {
                Button { withAnimation { isExpanded.wrappedValue.toggle() } } label: {
                    label(node).frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .selectionDisabled()
            }
        } else {
            label(node)
        }
    }

    private var isExpanded: Binding<Bool> {
        Binding(get: { expanded.contains(node.path) },
                set: { if $0 { expanded.insert(node.path) } else { expanded.remove(node.path) } })
    }
}

#Preview {
    NavigationStack { FileTreeView() }.environment(AppModel())
}
