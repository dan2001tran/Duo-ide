import SwiftUI

/// Sidebar plus detail on the open Duo; the split view collapses to one column when closed.
struct RootView: View {
    @Environment(AppModel.self) private var model
    // Room for a nested file name plus its +/- counts; grows with Dynamic Type, not with the device.
    @ScaledMetric private var sidebarWidth = 260
    // Half-open: the leading edge of a vertical fold, so the tree fills the left page and code the right.
    @State private var foldX: CGFloat?

    var body: some View {
        if model.isSignedIn {
            NavigationSplitView {
                FileTreeView()
                    .toolbar { SignOutButton() }
                    .navigationSplitViewColumnWidth(min: foldX ?? sidebarWidth * 0.75, ideal: foldX ?? sidebarWidth, max: foldX ?? sidebarWidth * 1.3)
            } detail: {
                // When the fold is active (half-open), keep code on the larger side of it, never across it.
                GeometryReader { geo in
                    let area = Self.area(geo.size, avoiding: geo.reservedRegions(kind: .division).map(\.frame))
                    detail
                        .frame(width: area.width, height: area.height)
                        .offset(x: area.minX, y: area.minY)
                }
                    .background(Theme.felt)
                    // The detail owns the title so every mode shows the open file's name.
                    .navigationTitle(model.selectedPath.map { ($0 as NSString).lastPathComponent } ?? "")
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationSubtitle(subtitle)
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
            .onGeometryChange(for: CGFloat?.self) { geo in
                geo.reservedRegions(kind: .division).map(\.frame).first { $0.height > $0.width }?.minX
            } action: { foldX = $0 }
            .task { await model.loadRepos() }
            .tint(Theme.brass)
        } else {
            // The sign-in lid stays on one side of a half-open fold, like the code does.
            GeometryReader { geo in
                let area = Self.area(geo.size, avoiding: geo.reservedRegions(kind: .division).map(\.frame))
                SignInView()
                    .frame(width: area.width, height: area.height)
                    .offset(x: area.minX, y: area.minY)
            }
                .tint(Theme.brass)
                .background(Theme.felt)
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

    /// "Sources/Auth · +14 −3": where the open file lives and how much the agent changed in it.
    private var subtitle: String {
        guard let path = model.selectedPath else { return "" }
        let folder = (path as NSString).deletingLastPathComponent
        let counts = model.change(for: path).map { "+\($0.additions) −\($0.deletions)" }
        return [folder.isEmpty ? nil : folder, counts].compactMap { $0 }.joined(separator: " · ")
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
