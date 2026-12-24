# Duo IDE build plan

A native SwiftUI app for iPhone Duo that opens a GitHub repo as a file tree, shows what an agent changed, and lets Dan edit a file and commit it. Product facts are in PRODUCT.md; Duo layout rules are in CLAUDE.md and bind every ticket.

## How it runs

- **Code source:** GitHub REST API over `URLSession`. No git on the device, no server.
- **Sign-in:** "Sign in with GitHub" opens GitHub's login page in the system browser sheet (`ASWebAuthenticationSession`) and redirects back to the app at `duoide://oauth`. The app exchanges the returned code for a token (with PKCE) and stores it in the Keychain.
- **Review:** the app compares the chosen branch with the repo's default branch. Changed files are marked in the tree and open as a diff.
- **Editing:** edit one file, write a commit message, commit straight to the current branch through the GitHub contents API.
- **Mac:** builds and tests run on the MacBook with `xcodebuild` and the "iPhone Duo" simulator. Installing on the real phone is Dan's step in Xcode.

## Design brief (Impeccable, Operate mode)

- **Job:** Dan, on the phone, checks an agent's branch. Task surface, so native controls and scanability outrank expression.
- **Shell:** `NavigationSplitView`. Sidebar is the file tree with a repo and branch picker and a "Changed only" filter. Detail is the code. Closed Duo collapses to a stack: tree, then code.
- **Liquid Glass:** system glass only (standard bars, `glassEffect`, glass button style). No hand-made blur. The focused diff hunk is glass too, over a soft colour wash (changed 2026-12-22, see DESIGN.md).
- **Colour:** one tint for interactive elements. Green and red carry added and removed lines and nothing else. Semantic system colours; light and dark both first-class.
- **Type:** SF for UI, system monospaced for code, all through Dynamic Type styles.
- **Signature move, the change rail:** a thin vertical strip beside the code that maps the whole file, with a mark wherever the agent changed lines. Tap or drag it to jump. The same add and remove counts appear as a small bar on each changed row in the tree.
- **Code view modes:** a segmented control switches File, Diff and Edit for the open file.
- **States every screen needs:** signed out, loading, empty repo or no changes, network error with retry, file too large, binary file, commit conflict.
- **Anti-goals:** no custom navigation bar, no custom back gesture, no hard-coded sizes, no text in the fold.

## Code rules (Ponytail)

- Smallest code that fully works. No wrappers, protocols or options that have one user.
- No third-party dependencies except one syntax highlighter (T4 picks it).
- Each ticket leaves one small Swift Testing test for any new parser or decoder.
- A known shortcut gets a `// shortcut: <limit>, <when to upgrade>` comment.
- Before finishing: the app builds for the iPhone Duo simulator and tests pass.

## Tickets

Order: T0, then T1, then T2 to T5 in parallel, then T6, then T7. Each parallel ticket owns its own files and touches no one else's.

### T0 Scaffold (first, alone)
- Create `DuoIDE.xcodeproj` with an app target and a test target, deployment target iOS 27.1, using folder-synchronised groups so later tickets add files without editing the project file.
- `DuoIDE/DuoIDEApp.swift`, `DuoIDE/AppModel.swift` (observable: token present, repo, branch, selected path, view mode), `DuoIDE/RootView.swift` (`NavigationSplitView` with placeholder views).
- Placeholder files the later tickets fill: `Views/FileTreeView.swift`, `Views/CodeView.swift`, `Views/DiffView.swift`, `Views/EditorView.swift`, `Views/ChangeRail.swift`.
- `.gitignore` for Xcode.
- Done: builds and launches on the iPhone Duo simulator, showing sidebar plus detail when open and a single column when closed.

### T1 GitHub client and browser sign-in (after T0, alone)
- `GitHub/GitHubClient.swift`: list repos, list branches, recursive tree for a branch, file contents, compare branch with default branch (changed files and patches), update a file (commit).
- `GitHub/Models.swift`: `Codable` types for those responses.
- `GitHub/GitHubAuth.swift`: GitHub OAuth web flow with PKCE through `ASWebAuthenticationSession`, callback `duoide://oauth`, scope `repo`. Check the `state` value on return. Read the current GitHub docs before writing it.
- `Keychain.swift` and `Views/SignInView.swift` (one "Sign in with GitHub" button, plus sign out). Look at `Ai-Macro-Tracker/ios/MacroTracker/Keychain.swift` and `APIError.swift` first and copy the pattern.
- Client ID and client secret come from `Secrets.xcconfig`, which is gitignored; commit `Secrets.example.xcconfig` with empty values. GitHub requires the secret for this flow even in native apps and says to ship it with PKCE.
- `// shortcut: client secret ships inside the app, move the code exchange to a small server before distributing beyond Dan's own phone`.
- Dan's step before T1 can be tested: register a GitHub OAuth app with callback `duoide://oauth` and put its client ID and secret in `Secrets.xcconfig`. Agents never create the app or handle the secret or Dan's password.
- Tests: decode saved JSON fixtures for each response; build the authorise URL and parse the callback URL.
- Done: Dan signs in through the browser sheet and the app lists his repos.

### T2 File tree (parallel)
- Owns `Views/FileTreeView.swift`.
- Repo and branch picker, collapsible folder tree from the recursive tree response, "Changed only" filter, add and remove bar on changed rows.
- Tests: building the nested tree from flat paths.

### T3 Diff view and change rail (parallel)
- Owns `Views/DiffView.swift`, `Views/ChangeRail.swift`, `Diff/PatchParser.swift`.
- Parse GitHub's unified patch text into lines; render a unified diff with line numbers and green and red line backgrounds; change rail that maps and jumps.
- Tests: patch parser on fixtures, including a file with no trailing newline and a renamed file.

### T4 Code view and highlighting (parallel)
- Owns `Views/CodeView.swift`, `Highlight/`.
- Read-only file view: monospaced, line numbers, horizontal scroll or wrap toggle, syntax colours.
- Pick one highlighter package that builds on iOS 27.1 and wrap nothing around it. If none builds cleanly, ship plain monospaced text and say so.
- Handles large and binary files with a clear message.

### T5 Editor and commit (parallel)
- Owns `Views/EditorView.swift`, `Views/CommitSheet.swift`.
- Edit the open file in a text editor, commit sheet with a message field, commit through T1's update call, show the conflict error if the file changed on GitHub and offer reload.
- Guard against losing unsaved edits when leaving the file or folding the phone.
- `// shortcut: one file per commit, switch to the Git data API when multi-file commits are needed`.

### T6 Integration and Duo pass (after T2 to T5)
- Wire the File, Diff and Edit segmented control and all states listed in the design brief.
- Apply the Liquid Glass and colour rules from the brief.
- Verify the hinge and fold APIs marked unverified in CLAUDE.md against the SDK; keep code text out of the fold if the API exists.
- Screenshot closed, half-open and open poses, in light and dark, at a large Dynamic Type size.

### T7 Review (last)
- Run the Ponytail review on the whole change and the Impeccable finish review on the T6 screenshots. Fix what they find. Write DESIGN.md from the built app.

## Bug tickets (found recording the demo, 2026-12-21)

T8 and T9 share `EditorView.swift` and T10 and T11 share `DiffView.swift`, so each pair goes to one agent. T12 stands alone. The three run in parallel.

### T8 Editor loses fast typing (highest priority)
- Owns `Views/EditorView.swift` (with T9).
- Repro: `-fixtures`, open `Sources/Login.swift`, Edit, tap the end of line 1, send a newline and "import OSLog" in one burst. Only the newline lands; the other characters vanish and the cursor jumps to the end of the file. One key at a time works.
- Done: burst typing keeps every character in order and the cursor stays put; the draft still survives folding and leaving Edit mode; unsaved-edit and commit-conflict handling still work.

### T9 Title and Commit button disappear while typing
- Owns `Views/EditorView.swift` (with T8).
- Repro: in Edit with the keyboard up and the text scrolled down, the title and Commit button are gone until you scroll to the top. Seen half-open and open.
- Done: both stay visible and tappable while the keyboard is up, at any scroll position, in all three poses.

### T10 Wrap collapses diff cards
- Owns `Views/DiffView.swift` (with T11).
- Repro: open pose, `Sources/Login.swift`, Diff, turn on Wrap lines. Each card shrinks to its header and about one clipped line.
- Done: with wrap on, every card shows all its rows with long lines wrapped, in all three poses; wrap off is unchanged.

### T11 Change strip jump scrolls a card sideways
- Owns `Views/DiffView.swift` (with T10).
- Repro: open pose, Diff, wrap off, tap the top mark on the change strip. The card scrolls sideways and hides its line numbers.
- Done: a jump moves only vertically and still lands on the right row.

### T12 Tapping a folder's name opens it as a file
- Owns `Views/FileTreeView.swift`.
- Repro: closed pose, tap the name "Sources". It opens as a file and shows "GitHub error 404". The arrow works.
- Done: tapping anywhere on a folder row expands or collapses it and never selects it, in all three poses; files still open.

## Feature tickets

### T13 Cloud dictation with your own OpenAI key
Merges after T8 and T9, because it also hooks into `EditorView.swift`.
- Why a key: a ChatGPT or Claude subscription cannot pay for speech-to-text in another app (OpenAI's sign-in flow excludes the transcription API; Anthropic bars it and has no audio input). Checked 2026-12-21.
- Owns new files `Dictation/Transcriber.swift` and `Views/DictationButton.swift`, plus the microphone usage text in `Info.plist`. Only small hooks in `Views/EditorView.swift` and `Views/CommitSheet.swift`.
- Mic button in the editor toolbar and the commit sheet: tap to record, tap to stop. The text lands at the cursor, replacing any selection (commit sheet: at the end of the message).
- Request: `POST https://api.openai.com/v1/audio/transcriptions`, multipart over `URLSession`, model `gpt-transcribe`, an m4a file, and the open file's identifiers as `keywords[]` (one line each, no `<` or `>`). Read `text` from the JSON reply. No other OpenAI model: the older ones shut down 2027-02-26.
- Key: Dan pastes it once into a secure field shown when no key is stored, and can replace or remove it. It lives in the existing `Keychain` helper only, never in the repo, `Secrets.xcconfig` or logs. That screen says audio and names from the open file go to OpenAI and are billed to the key.
- States: no key, microphone denied (with a way to Settings), recording, transcribing, key rejected, network error. Leaving the screen or backgrounding the app stops recording; the audio file is deleted afterwards.
- Text returned after the open file changed is never inserted into the other file.
- `-fixtures` answers the call with canned text, so nothing reaches the network.
- Tests: the multipart request, keyword extraction, reply decoding, insertion at a cursor and over a selection.
- Done: builds and tests pass; with `-fixtures`, dictated text lands at the cursor in the editor and in the commit message, in all three poses. A real transcription is Dan's check, with his own key.

## Local files and offline tickets (2026-12-22)

Order: T14, T15 and T17a in parallel, each owning its own files; merge; then T16; then T17b. The second wave shares `EditorView.swift` and `AppModel.swift`, so it is not parallel.

T14 to T17 are built on `local-files` (2026-12-22). Not tried: a real phone, an iCloud Drive folder, a real commit after being offline.

### T14 Drafts saved as files (parallel)
- Owns new `Storage/DraftStore.swift` and its tests, `Views/EditorView.swift`, `Views/FileTreeView.swift`, plus one line in `AppModel.swift` (`let drafts = DraftStore()`).
- One JSON file per edited file in Application Support (included in backups), keyed by source, branch and path. It holds the text, the text as loaded and the sha it started from. Replaces the editor's scene storage and the "Unsaved edits" screen: every file keeps its own draft.
- Written about half a second after typing stops, and at once when the editor goes away, the file changes or the app leaves the foreground. A failed write is shown, never swallowed.
- The tree marks files with a draft with a pencil, and the summary line counts them. Text equal to the loaded text is not a draft.
- A draft goes away when its commit succeeds or Dan chooses Discard Edits, which asks first.
- Done: drafts in two files both survive a force quit; the fast-typing fix (T8) still holds.

### T15 Offline copy for reading (parallel)
- Owns new `Storage/OfflineCache.swift` and its tests, `AppModel.swift`, `RootView.swift`, `Views/CodeView.swift`, `Fixtures.swift`.
- Keeps the last good repo list, branches, tree, changes and every opened file in Caches (not backed up). Read only when GitHub can't be reached (`APIError.transport`); any answer from GitHub, errors included, wins. Online always loads fresh.
- `AppModel.isOffline` drives a small "Offline, saved copy" note. A file never opened says it isn't saved for offline.
- Signing out deletes the copy. `-fixturesOffline` makes the canned repo fail as if there were no network.
- Done: after one online run, a relaunch offline shows the tree, the diff and any opened file.

### T16 Committing after being offline (second wave)
- Owns `Views/EditorView.swift`, `Views/CommitSheet.swift`, `Views/SignInView.swift`.
- Commit with no network says the edits are saved on the phone. Dan commits again himself when back online; nothing is sent automatically. The draft's sha still catches a file that changed on GitHub.
- Signing out deletes drafts too, and warns first when there are any.

### T17 Open a local project folder
- **T17a Folder access (parallel):** owns new `Storage/LocalFolder.swift` and its tests. Security-scoped bookmark for a picked folder, its file tree as `TreeEntry` values, reading a file as `FileContent`, and a save that refuses when the file changed since it was read. Skips `.git` and `node_modules`. Never reads or writes outside the folder.
- **T17b Folder in the app (second wave):** "Open Folder" (system picker), recent folders in the repository menu, usable without signing in. File and Edit only: no Diff, change rail or commit; Commit becomes Save. A folder whose access lapsed asks to be picked again.
- Done: a folder picked once reopens after a relaunch, its tree browses, and a saved edit is in the file, with no network.

## Not in this version

- Pull request comments, approve and merge.
- Direct connection to the Mac for uncommitted agent work.
- Multi-file commits, creating branches, search across the repo.
- Side-by-side diff on the open Duo.
- Downloading whole repos, committing automatically on reconnect, git inside local folders, showing drafts in the Files app.
