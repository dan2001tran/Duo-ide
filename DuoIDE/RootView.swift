import SwiftUI

/// Sidebar plus detail on the open Duo; the split view collapses to one column when closed.
struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.isSignedIn {
            NavigationSplitView {
                FileTreeView()
                    .toolbar { SignOutButton() }
            } detail: {
                CodeView()
            }
            .task { await model.loadRepos() }
        } else {
            SignInView()
        }
    }
}

#Preview {
    RootView().environment(AppModel())
}
