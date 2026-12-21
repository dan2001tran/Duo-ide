import SwiftUI

/// Sidebar plus detail on the open Duo; the split view collapses to one column when closed.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @State private var columns = NavigationSplitViewVisibility.automatic
    // Room for a nested file name plus its +/- counts; grows with Dynamic Type, not with the device.
    @ScaledMetric private var sidebarWidth = 260

    var body: some View {
        if model.isSignedIn {
            NavigationSplitView(columnVisibility: $columns) {
                FileTreeView()
                    .toolbar { SignOutButton() }
                    .navigationSplitViewColumnWidth(min: sidebarWidth * 0.75, ideal: sidebarWidth, max: sidebarWidth * 1.3)
            } detail: {
                // When the fold is active (half-open), keep code on the larger side of it, never across it.
                GeometryReader { geo in
                    let area = Self.area(geo.size, avoiding: geo.reservedRegions(kind: .division).map(\.frame))
                    detail
                        .frame(width: area.width, height: area.height)
                        .offset(x: area.minX, y: area.minY)
                }
                    // The detail owns the title so every mode shows the open file's name.
                    .navigationTitle(model.selectedPath.map { ($0 as NSString).lastPathComponent } ?? "")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if model.selectedPath != nil {
                            ToolbarItem(placement: .bottomBar) {
                                Picker("View", selection: Bindable(model).mode) {
                                    Text("File").tag(ViewMode.file)
                                    Text("Diff").tag(ViewMode.diff)
                                    Text("Edit").tag(ViewMode.edit)
                                }
                                .pickerStyle(.segmented)
                                .fixedSize()
                            }
                        }
                    }
            }
            // Half-open: hide the sidebar so the code gets the larger side of the fold; the sidebar button brings it back.
            .onGeometryChange(for: Bool.self) { !$0.reservedRegions(kind: .division).isEmpty } action: { folded in
                columns = folded ? .detailOnly : .automatic
            }
            .task { await model.loadRepos() }
        } else {
            SignInView()
        }
    }

    /// The biggest rect of `size` that is clear of the first fold band crossing it; all of it when there is none.
    static func area(_ size: CGSize, avoiding folds: [CGRect]) -> CGRect {
        let all = CGRect(origin: .zero, size: size)
        guard let fold = folds.first(where: { $0.intersects(all) })?.intersection(all) else { return all }
        let sides = [
            CGRect(x: 0, y: 0, width: size.width, height: fold.minY),
            CGRect(x: 0, y: fold.maxY, width: size.width, height: size.height - fold.maxY),
            CGRect(x: 0, y: 0, width: fold.minX, height: size.height),
            CGRect(x: fold.maxX, y: 0, width: size.width - fold.maxX, height: size.height),
        ]
        return sides.max { $0.width * $0.height < $1.width * $1.height }!
    }

    @ViewBuilder private var detail: some View {
        let change = model.selectedPath.flatMap { model.change(for: $0) }
        switch model.mode {
        case _ where model.selectedPath == nil:
            CodeView()   // shows "No file open"
        case .diff:
            if let change {
                DiffView(file: change)
            } else {
                ContentUnavailableView("No changes in this file", systemImage: "checkmark",
                                       description: Text("This file is the same as on the default branch."))
            }
        case _ where change?.status == "removed":
            // The file is gone from the branch, so there is nothing to load; its diff still shows what went.
            ContentUnavailableView {
                Label("Deleted on this branch", systemImage: "trash")
            } description: {
                Text("This file was removed on this branch.")
            } actions: {
                Button("Show Diff") { model.mode = .diff }
            }
        case .file:
            CodeView()
        case .edit:
            EditorView()
        }
    }
}

#Preview {
    RootView().environment(AppModel())
}
