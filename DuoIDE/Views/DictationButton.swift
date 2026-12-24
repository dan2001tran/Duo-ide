import AVFAudio
import SwiftUI

/// Mic button: tap to record, tap to stop, then `insert` gets the text. Touch and hold to change the OpenAI key.
struct DictationButton: View {
    /// The open file's text; its identifiers go along as spelling hints.
    let fileText: String
    /// In a form, the whole row takes the tap, not only the words.
    var fillsRow = false
    let insert: (String) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var phase = Phase.idle
    @State private var recorder: AVAudioRecorder?
    @State private var startedIn: [String?] = []
    @State private var work: Task<Void, Never>?
    @State private var editingKey = false
    @State private var failure: DictationError?

    private enum Phase { case idle, starting, recording, transcribing }

    private var openFile: [String?] { [model.repo?.fullName, model.branch, model.selectedPath] }

    var body: some View {
        Menu {
            Button("OpenAI Key", systemImage: "key") { editingKey = true }
        } label: {
            Group {
                switch phase {
                case .idle: Label("Dictate", systemImage: "mic")
                case .starting: Label("Starting", systemImage: "mic")
                case .recording: Label("Stop Recording", systemImage: "stop.circle.fill")
                case .transcribing: Label("Transcribing", systemImage: "waveform")
                }
            }
            .frame(maxWidth: fillsRow ? .infinity : nil, alignment: .leading)
            .contentShape(.rect)
        } primaryAction: {
            tap()
        }
        .disabled(phase == .starting || phase == .transcribing)
        .accessibilityHint("Touch and hold to change your OpenAI key")
        .onDisappear {
            work?.cancel()
            stopRecording(delete: true)
        }
        .onChange(of: scenePhase) {
            guard scenePhase == .background, phase == .recording || phase == .starting else { return }
            work?.cancel()   // a recorder still starting is thrown away when it arrives
            stopRecording(delete: true)
            failure = .interrupted
        }
        .sheet(isPresented: $editingKey) { OpenAIKeySheet() }
        .alert(isPresented: Binding { failure != nil } set: { if !$0 { failure = nil } }, error: failure) { failure in
            switch failure {
            case .microphoneDenied:
                Button("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
                Button("Cancel", role: .cancel) {}
            case .keyRejected:
                Button("Change Key") { editingKey = true }
                Button("Cancel", role: .cancel) {}
            default:
                Button("OK") {}
            }
        } message: { Text($0.detail) }
    }

    private func tap() {
        guard let key = Keychain.get(Transcriber.keychainKey) else {
            stopRecording(delete: true)
            editingKey = true
            return
        }
        work = Task {
            do {
                if phase == .idle { try await record() } else { try await transcribe(key: key) }
            } catch {
                guard !Task.isCancelled else { return }
                failure = error as? DictationError ?? .transport(error)
            }
        }
    }

    private func record() async throws {
        guard await AVAudioApplication.requestRecordPermission() else { throw DictationError.microphoneDenied }
        guard !Task.isCancelled, phase == .idle else { return }
        phase = .starting
        let started: AVAudioRecorder
        do {
            started = try await Self.startRecorder()
        } catch {
            phase = .idle
            throw DictationError.recordingFailed
        }
        guard !Task.isCancelled else {
            phase = .idle
            return Self.stop(started, delete: true)
        }
        recorder = started
        UIApplication.shared.isIdleTimerDisabled = true   // auto-lock would background the app and end the recording
        startedIn = openFile
        phase = .recording
    }

    /// Off the main actor: the audio system can take seconds to answer, and the app must stay usable meanwhile.
    private nonisolated static func startRecorder() async throws -> sending AVAudioRecorder {
        do {
            try AVAudioSession.sharedInstance().setCategory(.record)
            try AVAudioSession.sharedInstance().setActive(true)
            // Mono speech at 32 kbit/s: OpenAI's 25 MB limit is over an hour and a half away.
            let recorder = try AVAudioRecorder(url: .temporaryDirectory.appending(path: "\(UUID().uuidString).m4a"), settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 16_000, AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 32_000,
            ])
            guard recorder.record() else {
                recorder.deleteRecording()
                throw DictationError.recordingFailed
            }
            return recorder
        } catch {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            throw error
        }
    }

    private func transcribe(key: String) async throws {
        guard let url = recorder?.url else { return }
        stopRecording(delete: false)
        phase = .transcribing
        defer {
            try? FileManager.default.removeItem(at: url)
            phase = .idle
        }
        // The client's session is the canned one under `-fixtures`, so nothing reaches OpenAI there.
        let transcriber = Transcriber(key: key, session: model.client?.session ?? .shared)
        let text = try await transcriber.transcribe(Data(contentsOf: url), keywords: Transcriber.keywords(in: fileText))
        guard !Task.isCancelled, openFile == startedIn else { return }   // never into another file
        insert(text)
    }

    private func stopRecording(delete: Bool) {
        guard let recorder else { return }
        Self.stop(recorder, delete: delete)
        self.recorder = nil
        phase = .idle
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private static func stop(_ recorder: AVAudioRecorder, delete: Bool) {
        recorder.stop()
        if delete { recorder.deleteRecording() }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// Saves, replaces or removes the OpenAI key. It never shows the stored one.
private struct OpenAIKeySheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    private let hasKey = Keychain.get(Transcriber.keychainKey) != nil

    private var trimmed: String { key.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    SecureField(hasKey ? "Paste a new key" : "Paste your key", text: $key)
                } footer: {
                    Text("Dictation sends your recording and names from the open file to OpenAI, and OpenAI bills this key. The key stays in this iPhone's Keychain.")
                }
                if hasKey {
                    Button("Remove Key", role: .destructive) { save("") }
                }
            }
            .navigationTitle("OpenAI Key")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save(trimmed) }.disabled(trimmed.isEmpty) }
            }
        }
    }

    private func save(_ value: String) {
        Keychain.set(Transcriber.keychainKey, value)
        dismiss()
    }
}
