import SwiftUI

/// Sidebar: the branch's files as a collapsible tree; repo, branch and "Changed only" sit in a toolbar menu.
struct FileTreeView: View {
    @Environment(AppModel.self) private var model
    @State private var changedOnly = false

    var body: some View {
        // shortcut: rebuilds the tree on every render, cache it in AppModel if huge repos feel slow
        let nodes = FileNode.tree(changedOnly ? model.changes.map(\.filename)
                                              : model.tree.filter { $0.type == "blob" }.map(\.path))
        List(selection: Binding(get: { model.selectedPath }, set: { model.selectedPath = $0 })) {
            if nodes.isEmpty {
                state.frame(maxWidth: .infinity).listRowBackground(Color.clear)
            } else {
                Section {
                    OutlineGroup(nodes, children: \.children) { node in
                        row(node).selectionDisabled(node.children != nil)
                    }
                } footer: {
                    if model.treeTruncated && !changedOnly { Text("GitHub truncated this tree; some files are missing.") }
                }
            }
        }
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

#Preview {
    NavigationStack { FileTreeView() }.environment(AppModel())
}
