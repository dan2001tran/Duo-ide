import AuthenticationServices
import SwiftUI

/// Signed-out screen: one "Sign in with GitHub" button that opens GitHub in the browser sheet.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.webAuthenticationSession) private var webAuth
    @State private var error: String?
    @State private var working = false

    var body: some View {
        ContentUnavailableView {
            Label("Duo IDE", systemImage: "chevron.left.forwardslash.chevron.right")
        } description: {
            Text(error ?? "Sign in to open your GitHub repositories.")
        } actions: {
            Button { Task { await signIn() } } label: {
                // White fails contrast on the bright dark-mode accent; this ink passes in both.
                Text("Sign in with GitHub").foregroundStyle(Theme.onAccent)
            }
                .buttonStyle(.borderedProminent)
                .disabled(working)
            Menu("Open Folder") { FolderMenuItems() }
        }
        // The first screen already sits on a glass lid over the wash, like every specimen after it.
        .frame(maxWidth: 420, maxHeight: 360)
        .background { Color.clear.glassEffect(.regular.tint(Theme.lid), in: .rect(cornerRadius: 28)) }
        .padding(24)
    }

    private func signIn() async {
        guard let auth = GitHubAuth.fromBundle() else { error = AuthError.notConfigured.localizedDescription; return }
        working = true
        defer { working = false }
        do {
            let callback = try await webAuth.authenticate(using: auth.authorizeURL,
                                                          callback: .customScheme(GitHubAuth.callbackScheme),
                                                          additionalHeaderFields: [:])
            model.signIn(token: try await auth.token(for: try auth.code(from: callback)))
            error = nil
        } catch ASWebAuthenticationSessionError.canceledLogin {
            // Dan closed the sheet; stay quiet.
        } catch {
            self.error = error.localizedDescription
        }
    }
}

struct SignOutButton: View {
    @Environment(AppModel.self) private var model
    @State private var confirming = false

    var body: some View {
        Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right") {
            model.drafts.flush()
            if model.githubDrafts.isEmpty { model.signOut() } else { confirming = true }
        }
        .alert("Sign out and delete your drafts?", isPresented: $confirming) {
            Button("Delete Drafts and Sign Out", role: .destructive) {
                model.deleteGitHubDrafts()
                model.signOut()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let count = model.githubDrafts.count
            Text("\(count) \(count == 1 ? "file has" : "files have") edits you haven't committed. You can't undo this.")
        }
    }
}

/// Recent local folders, then the system picker, which RootView presents.
struct FolderMenuItems: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ForEach(LocalFolder.recents()) { folder in
            Button(folder.name, systemImage: "folder") { Task { await model.open(folder) } }
        }
        Button("Choose Folder…", systemImage: "folder.badge.plus") { model.isPickingFolder = true }
    }
}
