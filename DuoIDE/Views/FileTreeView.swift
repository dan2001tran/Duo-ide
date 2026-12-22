import SwiftUI

/// Sidebar: the branch's files as a collapsible tree; repo, branch and "Changed only" sit in a toolbar menu.
struct FileTreeView: View {
    var closed = true
    @Environment(AppModel.self) private var model
    @State private var changedOnly = false
    @State private var expanded: Set<String> = []

    var body: some View {
        // shortcut: rebuilds the tree on every render, cache it in AppModel if huge repos feel slow
        let paths = changedOnly ? model.changes.map(\.filename) : model.tree.filter { $0.type == "blob" }.map(\.path)
        let nodes = FileNode.tree(paths)
        List(selection: Binding(get: { model.selectedPath }, set: { path in
            // The list can still select a folder row despite selectionDisabled; only files may open.
            if path.map(paths.contains) ?? true { model.selectedPath = path }
        })) {
            if nodes.isEmpty {
                state.frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(nodes) { TreeRow(node: $0, expanded: $expanded, label: row) }
                        // Closed, the list draws opaque cards; let the wash through. Open, the system sidebar is already clear.
                        .listRowBackground(closed ? Theme.lidDimmed : nil)
                } header: {
                    if !model.changes.isEmpty { summary }
                } footer: {
                    if model.treeTruncated && !changedOnly { Text("GitHub truncated this tree; some files are missing.") }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(closed ? .clear : Theme.lid)   // the system sidebar glass alone turns grey in dark mode
        .navigationTitle(model.repo?.name ?? "Repositories")
        .navigationSubtitle(model.branch ?? "")
        .toolbar {
            // Repo, branch and filter live in one menu so the tree starts at the top of the narrow sidebar.
            if !model.repos.isEmpty {
                Menu {
                    repoPicker
                    if model.repo != nil {
                        Picker("Branch", selection: Binding(get: { model.branch }, set: { branch in
                            if let branch { Task { await model.open(branch: branch) } }
                        })) {
                            ForEach(model.branches) { Text($0.name).tag(Optional($0.name)) }
                        }
                        .pickerStyle(.menu)
                        Toggle("Changed only", isOn: $changedOnly)
                    }
                } label: {
                    Label("Repository, branch and filter", systemImage: changedOnly ? "line.3.horizontal.decrease.circle.fill"
                                                                                    : "line.3.horizontal.decrease.circle")
                }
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

    /// "4 changed  +86 −4": how much the agent touched on this branch.
    private var summary: some View {
        let added = model.changes.reduce(0) { $0 + $1.additions }, removed = model.changes.reduce(0) { $0 + $1.deletions }
        return HStack(spacing: 6) {
            Text("\(model.changes.count) changed").foregroundStyle(Theme.accent)
            Text("+\(added)").foregroundStyle(Theme.addedInk)
            Text("−\(removed)").foregroundStyle(Theme.removedInk)
        }
        .font(.footnote.monospacedDigit().weight(.semibold))
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(model.changes.count) files changed, \(added) lines added, \(removed) removed")
    }

    private func row(_ node: FileNode) -> some View {
        let change = node.children == nil ? model.change(for: node.path) : nil
        // A folder takes the accent mark when anything inside it changed, so collapsed folders still lead to the work.
        let touched = change != nil || (node.children != nil && model.changes.contains { $0.filename.hasPrefix(node.path + "/") })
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
            if let change {
                Spacer()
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
            }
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
        if let branch = model.branch { await model.open(branch: branch) }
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
