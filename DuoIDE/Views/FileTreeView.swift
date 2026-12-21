import SwiftUI

// Placeholder; T2 owns this file. Lists repos, then the open repo's paths, so sign-in can be checked.
struct FileTreeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let repo = model.repo {
            List(model.tree) { Text($0.path) }
                .navigationTitle(repo.name)
        } else {
            List(model.repos) { repo in
                Button(repo.fullName) { Task { await model.open(repo) } }
            }
            .navigationTitle("Repositories")
        }
    }
}
