import SwiftUI

/// Signed-out screen: sign in with a code on GitHub or with a pasted token, or open a local folder.
struct SignInView: View {
    @Environment(AppModel.self) private var model
    @State private var signIn = DeviceSignIn()
    @State private var enteringToken = false
    /// nil when the build has no client ID; then a token is the only way in.
    private let auth = GitHubAuth.current

    var body: some View {
        // The scroll view only steps in when large text outgrows the lid.
        ViewThatFits(in: .vertical) {
            content
            ScrollView { content }
        }
        // The first screen already sits on a glass lid over the wash, like every specimen after it.
        .frame(maxWidth: 420, maxHeight: 360)
        .clipShape(.rect(cornerRadius: 28))
        .background { Color.clear.glassEffect(.regular.tint(Theme.lid), in: .rect(cornerRadius: 28)) }
        .padding(24)
        .onDisappear { signIn.cancel() }
        .onChange(of: signIn.code?.userCode) { if signIn.code != nil { AccessibilityNotification.ScreenChanged().post() } }
        .onChange(of: signIn.failure) { if let failure = signIn.failure { AccessibilityNotification.Announcement(failure).post() } }
        .sheet(isPresented: $enteringToken) { TokenSheet(session: auth?.session ?? .shared) }
    }

    @ViewBuilder private var content: some View {
        if let code = signIn.code {
            DeviceCodePanel(code: code) { signIn.cancel() }
        } else {
            start
        }
    }

    private var start: some View {
        VStack(spacing: 4) {
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(.largeTitle)).imageScale(.large)
                .foregroundStyle(.secondary)
                .padding(.bottom, 10)
                .accessibilityHidden(true)
            Text("Duo IDE").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text(auth == nil ? AuthError.notConfigured.localizedDescription : signIn.failure ?? "Sign in to open your GitHub repositories.")
                .font(.subheadline).foregroundStyle(.secondary)
                .padding(.bottom, 14)
            if let auth {
                ProminentButton("Sign in with GitHub") { signIn.start(auth) { model.signIn(token: $0) } }
                    .disabled(signIn.isRunning)
                Button { enteringToken = true } label: { Text("Sign in with Token").frame(minHeight: 44) }
            } else {
                ProminentButton("Sign in with Token") { enteringToken = true }
            }
            Menu { FolderMenuItems() } label: { Text("Open Folder").frame(minHeight: 44) }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
    }
}

/// The code to enter on GitHub, shown while the app waits for the user to approve it there.
private struct DeviceCodePanel: View {
    let code: DeviceCode
    let cancel: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var copied = false

    var body: some View {
        VStack(spacing: 4) {
            Text("Enter this code on GitHub").font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text("Copy it, open GitHub, and paste it there. You’ll be signed in here.")
                .font(.subheadline).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { codeText; copyButton }
                VStack(spacing: 0) { codeText.minimumScaleFactor(0.5); copyButton }
            }
            .padding(.horizontal, 16).padding(.vertical, 4)
            .background(Theme.tag, in: .rect(cornerRadius: 16))
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.hairline) }
            .padding(.vertical, 12)
            ProminentButton("Open GitHub") { openURL(code.verificationUri) }
            HStack(spacing: 8) {
                ProgressView().tint(.secondary)
                Text("Waiting for GitHub").font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(.top, 8)
            Button(action: cancel) { Text("Cancel").frame(minHeight: 44) }
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    private var codeText: some View {
        Text(code.userCode).font(.title.monospaced().weight(.semibold)).lineLimit(1).speechSpellsOutCharacters()
    }

    private var copyButton: some View {
        Button {
            UIPasteboard.general.string = code.userCode
            copied = true
        } label: {
            Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "square.on.square").frame(minHeight: 44)
        }
    }
}

/// Signs in with a personal access token, for builds or accounts where the GitHub code doesn't work.
private struct TokenSheet: View {
    let session: URLSession
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""
    @State private var error: String?
    @State private var check: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        SecureField("Paste your token", text: $token)
                        // Borderless, or the whole row would trigger it.
                        Button("Paste") { token = UIPasteboard.general.string ?? token }.buttonStyle(.borderless)
                    }
                    .disabled(check != nil)
                } footer: {
                    VStack(alignment: .leading, spacing: 8) {
                        if let error { Text(error).bold().foregroundStyle(Color.primary) }
                        Text("Use a personal access token with the repo scope. Duo IDE checks it with GitHub, then keeps it in this iPhone’s Keychain.")
                    }
                }
                Link("Create a Token on GitHub", destination: URL(string: "https://github.com/settings/tokens/new?scopes=repo&description=Duo%20IDE")!)
            }
            .navigationTitle("GitHub Token")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        check?.cancel()   // now, not after the closing animation, or a late answer still signs in
                        dismiss()
                    }
                    .tint(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if check != nil {
                        ProgressView()
                    } else {
                        Button { check = Task { await send() } } label: { Text("Sign In").foregroundStyle(isEmpty ? AnyShapeStyle(.secondary) : AnyShapeStyle(Theme.onAccent)) }
                            .buttonStyle(.borderedProminent)
                            .disabled(isEmpty)
                    }
                }
            }
        }
        .tint(Theme.accent)
        .presentationDetents([.fraction(0.75), .large])
        // Solid, or the lid's blue button glows through behind the footnote.
        .presentationBackground(Color(.systemGroupedBackground))
        .interactiveDismissDisabled(check != nil)
        .onDisappear { check?.cancel() }
    }

    private var isEmpty: Bool { token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    private func send() async {
        error = nil
        defer { check = nil }
        do {
            try await model.signIn(pastedToken: token, session: session)
            dismiss()
        } catch {
            guard !Task.isCancelled else { return }
            self.error = error.localizedDescription
            AccessibilityNotification.Announcement(error.localizedDescription).post()
        }
    }
}

/// The one filled button on the lid.
private struct ProminentButton: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            // White fails contrast on the bright dark-mode accent; this ink passes in both.
            Text(title).foregroundStyle(Theme.onAccent).padding(.horizontal, 8).frame(minHeight: 30)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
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
