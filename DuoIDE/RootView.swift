import SwiftUI

/// Sidebar plus detail on the open Duo; the split view collapses to one column when closed.
struct RootView: View {
    var body: some View {
        NavigationSplitView {
            FileTreeView()
        } detail: {
            CodeView()
        }
    }
}

#Preview {
    RootView().environment(AppModel())
}
