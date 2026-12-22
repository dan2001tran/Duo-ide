import SwiftUI

/// Edits `AppModel.selectedPath` and commits it to the current branch.
/// The draft lives in scene storage, so folding the phone or leaving Edit mode keeps it,
/// and opening a different file while it has edits asks before discarding them.
// shortcut: one file per commit, switch to the Git data API when multi-file commits are needed
struct EditorView: View {
    @Environment(AppModel.self) private var model

    // One draft per scene: which file it is, the sha it started from, the text as loaded, and the edited text.
    @SceneStorage("editor.repo") private var draftRepo = ""
    @SceneStorage("editor.branch") private var draftBranch = ""
    @SceneStorage("editor.path") private var draftPath = ""
    @SceneStorage("editor.sha") private var sha = ""
    @SceneStorage("editor.base") private var base = ""
    @SceneStorage("editor.text") private var savedText = ""

    // Scene storage and @State can both read back older text while keystrokes are still queued, and
    // TextEditor then overwrites the newer ones. A reference always reads current, so the editor uses
    // that and storage only gets a copy.
    @State private var draft = Draft()
    @State private var state = LoadState.loading
    @State private var showCommit = false
    @State private var conflicted = false
    @State private var showConflict = false

    enum LoadState { case loading, ready, unsupported(String), failed(String), otherDraft }
    enum Action: Equatable { case reuse, fetch, ask }

    /// Reuse the stored draft for the same file (a rebuilt view must not refetch over it),
    /// ask before replacing a draft with edits, otherwise fetch.
    static func action(open: [String], draft: [String], dirty: Bool) -> Action {
        if open == draft { return .reuse }
        return dirty ? .ask : .fetch
    }

    @Observable final class Draft { var text = ""; var selection: TextSelection? }

    private var text: String {
        get { draft.text }
        nonmutating set { (draft.text, savedText) = (newValue, newValue) }
    }
    private var isDirty: Bool { !draftPath.isEmpty && text != base }
    private var draftName: String { (draftPath as NSString).lastPathComponent }
    private var openKey: [String] { [model.repo?.fullName ?? "", model.branch ?? "", model.selectedPath ?? ""] }

    var body: some View {
        content
            .task(id: openKey) { await load() }
            // With the keyboard up the system hides the title and Commit on scroll.
            .toolbarMinimizationBehavior(.never, for: .navigationBar)
            .toolbar {
                if case .ready = state {
                    ToolbarItem(placement: .primaryAction) {
                        DictationButton(fileText: text) { draft.selection = text.insert(dictated: $0, at: draft.selection) }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Commit") { showCommit = true }.disabled(!isDirty)
                    }
                }
            }
            .sheet(isPresented: $showCommit, onDismiss: { if conflicted { conflicted = false; showConflict = true } }) {
                CommitSheet(fileName: draftName, fileText: text, commit: commit)
            }
            .alert("\(draftName) changed on GitHub", isPresented: $showConflict) {
                Button("Reload from GitHub", role: .destructive) { Task { await fetch() } }
                Button("Keep My Edits", role: .cancel) {}
            } message: {
                Text("Someone committed to this file after you opened it, so your commit was refused. Reloading gets their version and discards your edits.")
            }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .ready:
            TextEditor(text: Binding(get: { text }, set: { text = $0 }),
                       selection: Binding(get: { draft.selection }, set: { draft.selection = $0 }))
                .font(.callout.monospaced())
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .scrollContentBackground(.hidden)
                .padding(.leading)   // line up with the File view's margin instead of UITextView's few points
                .background(Theme.felt)
        case .unsupported(let reason):
            ContentUnavailableView("Can't edit this file", systemImage: "doc.badge.ellipsis", description: Text(reason))
        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't load file", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Retry") { Task { await fetch() } }
            }
        case .otherDraft:
            ContentUnavailableView {
                Label("Unsaved edits", systemImage: "pencil")
            } description: {
                Text("\(draftPath) on \(draftBranch) has edits you haven't committed.")
            } actions: {
                if draftRepo == model.repo?.fullName && draftBranch == model.branch {
                    Button("Back to \(draftName)") { model.selectedPath = draftPath }
                } else {
                    Text("Switch to \(draftBranch) to get back to them.")
                }
                Button("Discard Edits", role: .destructive) { Task { await fetch() } }
            }
        }
    }

    private func load() async {
        guard model.selectedPath != nil else { return }
        draft.text = savedText
        switch Self.action(open: openKey, draft: [draftRepo, draftBranch, draftPath], dirty: isDirty) {
        case .reuse: state = .ready
        case .ask: state = .otherDraft
        case .fetch: await fetch()
        }
    }

    /// Loads the open file from GitHub and makes it the draft, replacing any edits.
    private func fetch() async {
        guard let path = model.selectedPath else { return }
        let key = openKey
        state = .loading
        do {
            let file = try await model.loadFile(path)
            guard !Task.isCancelled else { return }
            guard let loaded = file.text else {
                state = .unsupported(file.encoding == "base64"
                    ? "This is a binary file."
                    : "This file is too large to edit here (\(file.size.formatted(.byteCount(style: .file)))).")
                return
            }
            (draftRepo, draftBranch, draftPath) = (key[0], key[1], key[2])
            draft.selection = nil   // its indices belong to the old text
            (sha, base, text) = (file.sha, loaded, loaded)
            state = .ready
        } catch {
            guard !Task.isCancelled else { return }
            state = .failed(error.localizedDescription)
        }
    }

    /// Called by CommitSheet. A conflict closes the sheet and offers a reload; other errors stay in the sheet.
    private func commit(_ message: String) async throws {
        let sent = text
        do {
            let result = try await model.commit(path: draftPath, text: sent, sha: sha, message: message)
            (sha, base) = (result.content.sha, sent)
        } catch APIError.conflict {
            conflicted = true
        }
    }
}
