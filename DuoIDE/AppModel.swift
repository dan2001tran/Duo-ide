import Foundation
import Observation

enum ViewMode: String, CaseIterable, Identifiable {
    case file, diff, edit
    var id: Self { self }
}

/// Shared state: which repo, branch and file are open, and how the file is shown.
@Observable @MainActor
final class AppModel {
    var hasToken = false
    var repo: String?
    var branch: String?
    var selectedPath: String?
    var mode = ViewMode.file
}
