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

    var body: some View {
        Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right") { model.signOut() }
    }
}
