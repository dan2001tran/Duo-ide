import SwiftUI

/// Sidebar: repo and branch pickers, a "Changed only" filter, and the branch's files as a collapsible tree.
struct FileTreeView: View {
    @Environment(AppModel.self) private var model
    @State private var changedOnly = false

    var body: some View {
        // shortcut: rebuilds the tree on every render, cache it in AppModel if huge repos feel slow
        let nodes = FileNode.tree(changedOnly ? model.changes.map(\.filename)
                                              : model.tree.filter { $0.type == "blob" }.map(\.path))
        List(selection: Binding(get: { model.selectedPath }, set: { model.selectedPath = $0 })) {
            Section {
                if !model.repos.isEmpty {
                    Picker("Repository", selection: Binding(get: { model.repo }, set: { repo in
                        if let repo { Task { await model.open(repo) } }
                    })) {
                        if model.repo == nil { Text("Choose…").tag(Repo?.none) }
                        ForEach(model.repos) { Text($0.fullName).tag(Optional($0)) }
                    }
                }
                if model.repo != nil {
                    Picker("Branch", selection: Binding(get: { model.branch }, set: { branch in
                        if let branch { Task { await model.open(branch: branch) } }
                    })) {
                        ForEach(model.branches) { Text($0.name).tag(Optional($0.name)) }
                    }
                    Toggle("Changed only", isOn: $changedOnly)
                }
            } footer: {
                if model.treeTruncated && !changedOnly { Text("GitHub truncated this tree; some files are missing.") }
            }
            if nodes.isEmpty {
                state.frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else {
                OutlineGroup(nodes, children: \.children) { node in
                    row(node).selectionDisabled(node.children != nil)
                }
            }
        }
        .navigationTitle(model.repo?.name ?? "Repositories")
    }

    private func row(_ node: FileNode) -> some View {
        HStack {
            Label(node.name, systemImage: node.children == nil ? "doc" : "folder")
                .lineLimit(1)
            if node.children == nil, let change = model.change(for: node.path) {
                Spacer()
                HStack(spacing: 4) {
                    Text("+\(change.additions)").foregroundStyle(.green)
                    Text("−\(change.deletions)").foregroundStyle(.red)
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
            ContentUnavailableView(model.repos.isEmpty ? "No repositories" : "Choose a repository",
                                   systemImage: "folder")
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

#Preview {
    NavigationStack { FileTreeView() }.environment(AppModel())
}
