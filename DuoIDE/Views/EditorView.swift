import SwiftUI

/// Edits `AppModel.selectedPath` and commits it to the current branch, or saves it when a local folder is open.
/// Every file keeps its own draft in `AppModel.drafts` until it is committed, saved or discarded.
// shortcut: one file per commit, switch to the Git data API when multi-file commits are needed
struct EditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    @State private var state = LoadState.loading
    @State private var showCommit = false
    @State private var conflicted = false
    @State private var showConflict = false
    @State private var showDiscard = false
    @State private var isSaving = false
    @State private var saveError: String?

    // Where versions before DraftStore kept their only draft; read once by `migrate`.
    @SceneStorage("editor.repo") private var oldRepo = ""
    @SceneStorage("editor.branch") private var oldBranch = ""
    @SceneStorage("editor.path") private var oldPath = ""
    @SceneStorage("editor.sha") private var oldSha = ""
    @SceneStorage("editor.base") private var oldBase = ""
    @SceneStorage("editor.text") private var oldText = ""

    enum LoadState { case loading, ready(OpenFile), unsupported(String), failed(String) }

    private var file: OpenFile? { if case .ready(let file) = state { file } else { nil } }
    private var fileName: String { ((model.selectedPath ?? "") as NSString).lastPathComponent }
    private var openKey: [String] { [model.source, model.branch ?? "", model.selectedPath ?? ""] }

    var body: some View {
        content
            .task(id: openKey) { await load() }
            .onDisappear { model.drafts.flush() }
            .onChange(of: scenePhase) { if scenePhase != .active { model.drafts.flush() } }
            // With the keyboard up the system hides the title and Commit on scroll.
            .toolbarMinimizationBehavior(.never, for: .navigationBar)
            .toolbar {
                if let file {
                    ToolbarItem(placement: .primaryAction) {
                        DictationButton(fileText: file.draft.text) {
                            file.selection = text(of: file).wrappedValue.insert(dictated: $0, at: file.selection)
                        }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        if model.folder != nil {
                            Button("Save") { Task { await save() } }.disabled(!file.isDirty || isSaving)
                        } else {
                            Button("Commit") { showCommit = true }.disabled(!file.isDirty)
                        }
                    }
                    ToolbarItem(placement: .secondaryAction) {
                        Button("Discard Edits", systemImage: "trash", role: .destructive) { showDiscard = true }
                            .disabled(!file.isDirty)
                    }
                }
            }
            .sheet(isPresented: $showCommit, onDismiss: { if conflicted { conflicted = false; showConflict = true } }) {
                CommitSheet(fileName: fileName, fileText: file?.draft.text ?? "", commit: commit)
            }
            .alert("\(fileName) changed \(model.folder == nil ? "on GitHub" : "in the folder")", isPresented: $showConflict) {
                Button(model.folder == nil ? "Reload from GitHub" : "Reload File", role: .destructive) { Task { await fetch() } }
                Button("Keep My Edits", role: .cancel) {}
            } message: {
                Text(model.folder == nil
                    ? "Someone committed to this file after you opened it, so your commit was refused. Reloading gets their version and discards your edits."
                    : "Another app changed or removed this file after you opened it, so your save was refused. Reloading gets that version and discards your edits.")
            }
            .alert("Couldn't save \(fileName)", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
                Button("OK") {}
            } message: {
                Text(saveError ?? "")
            }
            .alert("Discard your edits to \(fileName)?", isPresented: $showDiscard) {
                Button("Discard Edits", role: .destructive) { discard() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The file goes back to how it was when you opened it. You can't undo this.")
            }
    }

    @ViewBuilder private var content: some View {
        switch state {
        case .loading:
            ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
        case .ready(let file):
            TextEditor(text: text(of: file), selection: Bindable(file).selection)
                .font(.callout.monospaced())
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .scrollContentBackground(.hidden)
                .padding(.leading)   // line up with the File view's margin instead of UITextView's few points
                .padding(.trailing, 1)   // off the edge, or it runs under Duo's side bar and typing scrolls it sideways
                .id(ObjectIdentifier(file))   // a new text view per file, so Undo never brings back another file's text
                .safeAreaInset(edge: .top, spacing: 0) {
                    if let error = model.drafts.writeError {
                        Label("Your edits aren't saved on this phone. \(error)", systemImage: "exclamationmark.triangle")
                            .font(.footnote)
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.bar)
                    }
                }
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
        }
    }

    private func text(of file: OpenFile) -> Binding<String> {
        Binding(get: { file.draft.text }, set: {
            guard $0 != file.draft.text else { return }
            file.draft.text = $0
            model.drafts.saveSoon(file.draft)
        })
    }

    private func load() async {
        guard let path = model.selectedPath else { return }
        migrate()
        model.drafts.flush()
        // A clean file from a folder is read again: another app, or iCloud, may have changed it.
        if let open = model.drafts.open, model.folder == nil || open.isDirty, [open.draft.source, open.draft.branch, open.draft.path] == openKey {
            state = .ready(open)
        } else if let draft = model.drafts.draft(source: openKey[0], branch: openKey[1], path: path) {
            show(draft)
        } else {
            await fetch()
        }
    }

    private func show(_ draft: Draft) {
        let file = OpenFile(draft)
        model.drafts.open = file
        state = .ready(file)
    }

    private func migrate() {
        guard !oldPath.isEmpty else { return }
        if oldText != oldBase, model.drafts.draft(source: oldRepo, branch: oldBranch, path: oldPath) == nil {
            model.drafts.save(Draft(source: oldRepo, branch: oldBranch, path: oldPath, text: oldText, base: oldBase, sha: oldSha))
            guard model.drafts.writeError == nil else { return }
        }
        (oldPath, oldBase, oldText) = ("", "", "")
    }

    /// Loads the open file from GitHub, replacing any edits once it has arrived.
    private func fetch() async {
        guard let path = model.selectedPath else { return }
        let key = openKey
        state = .loading
        do {
            let file = try await model.loadFile(path)
            guard !Task.isCancelled, key == openKey else { return }
            guard let loaded = file.text else {
                state = .unsupported(file.encoding == "base64"
                    ? "This is a binary file."
                    : "This file is too large to edit here (\(file.size.formatted(.byteCount(style: .file)))).")
                return
            }
            let draft = Draft(source: key[0], branch: key[1], path: path, text: loaded, base: loaded, sha: file.sha)
            model.drafts.remove(draft)
            show(draft)
        } catch {
            guard !Task.isCancelled, key == openKey else { return }
            state = .failed(error.localizedDescription)
        }
    }

    /// Goes back to the text as loaded, which works without a network.
    private func discard() {
        guard var draft = file?.draft else { return }
        model.drafts.remove(draft)
        draft.text = draft.base
        show(draft)
    }

    /// Called by CommitSheet. A conflict closes the sheet and offers a reload; other errors stay in the sheet.
    private func commit(_ message: String) async throws {
        guard let file else { return }
        let sent = file.draft.text
        do {
            let result = try await model.commit(path: file.draft.path, text: sent, sha: file.draft.sha, message: message)
            (file.draft.sha, file.draft.base) = (result.content.sha, sent)
            model.drafts.save(file.draft)   // removes it, unless more was typed meanwhile
        } catch APIError.conflict {
            conflicted = true
        } catch APIError.transport {
            model.drafts.flush()
            throw OfflineCommitError(saved: model.drafts.writeError == nil)
        }
    }

    /// Writes the draft to its file in the open folder.
    private func save() async {
        guard let file, let folder = model.folder else { return }
        isSaving = true
        defer { isSaving = false }
        let sent = file.draft.text
        do {
            file.draft.sha = try await folder.write(file.draft.path, text: sent, expecting: file.draft.sha)
            file.draft.base = sent
            model.drafts.save(file.draft)   // removes it, unless more was typed meanwhile
        } catch APIError.conflict {
            showConflict = true
        } catch {
            saveError = error.localizedDescription
        }
    }
}

private struct OfflineCommitError: LocalizedError {
    let saved: Bool
    var errorDescription: String? {
        "GitHub can't be reached, so nothing was committed. " + (saved
            ? "Your edits are saved on this phone. Commit again when you're back online."
            : "Your edits aren't saved on this phone either, so keep the app open.")
    }
}

/// The file being edited. A class because @State and storage can read back older text while keystrokes are
/// still queued, and TextEditor then overwrites the newer ones. A reference always reads current.
@Observable @MainActor
final class OpenFile {
    var draft: Draft
    var selection: TextSelection?
    var isDirty: Bool { draft.text != draft.base }

    init(_ draft: Draft) { self.draft = draft }
}
