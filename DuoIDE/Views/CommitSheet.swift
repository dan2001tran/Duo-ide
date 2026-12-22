import SwiftUI

/// Asks for a commit message and runs `commit`. Closes when it returns; shows the error if it throws.
struct CommitSheet: View {
    let fileName: String
    let fileText: String
    let commit: (String) async throws -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var message: String
    @State private var isCommitting = false
    @State private var error: String?

    init(fileName: String, fileText: String, commit: @escaping (String) async throws -> Void) {
        self.fileName = fileName
        self.fileText = fileText
        self.commit = commit
        _message = State(initialValue: "Update \(fileName)")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Message", text: $message, axis: .vertical)
                    DictationButton(fileText: fileText, fillsRow: true) { message += (message.last?.isWhitespace ?? true ? "" : " ") + $0 }
                        .disabled(isCommitting)
                } footer: {
                    Text("Commits \(fileName) straight to the current branch.")
                }
                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle") }
                }
            }
            .navigationTitle("Commit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(isCommitting)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isCommitting {
                        ProgressView()
                    } else {
                        Button("Commit") { Task { await send() } }
                            .disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
        }
        .interactiveDismissDisabled(isCommitting)
    }

    private func send() async {
        isCommitting = true
        defer { isCommitting = false }
        do {
            try await commit(message)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
