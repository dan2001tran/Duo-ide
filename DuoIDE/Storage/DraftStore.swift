import CryptoKit
import Foundation
import Observation

/// One file's uncommitted edits.
struct Draft: Codable, Equatable {
    var source: String            // the repo's full name
    var branch: String
    var path: String
    var text: String
    var base: String              // the text as loaded
    var sha: String               // the version `base` came from; a commit is refused if GitHub has moved on
}

/// Keeps one JSON file per edited file, so edits survive the app being killed.
@Observable @MainActor
final class DraftStore {
    /// Why some edits exist only in memory; nil once everything is on disk.
    private(set) var writeError: String?
    /// Draft files that couldn't be read. They stay on disk.
    private(set) var unreadable: Set<String> = []
    /// The file in the editor. Kept here so a view rebuilt by folding picks up the same live text.
    @ObservationIgnored var open: OpenFile?

    private let directory: URL
    private var drafts: [String: Draft] = [:]   // by file name
    @ObservationIgnored private var unsaved: Set<String> = []
    @ObservationIgnored private var pending: Draft?
    @ObservationIgnored private var timer: Task<Void, Never>?

    init(directory: URL = .applicationSupportDirectory.appending(path: "Drafts")) {
        self.directory = directory
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "json" {
            do {
                drafts[file.lastPathComponent] = try JSONDecoder().decode(Draft.self, from: Data(contentsOf: file))
            } catch {
                unreadable.insert(file.lastPathComponent)
            }
        }
    }

    func draft(source: String, branch: String, path: String) -> Draft? {
        drafts[Self.fileName(source, branch, path)]
    }

    func drafts(source: String, branch: String) -> [Draft] {
        drafts.values.filter { $0.source == source && $0.branch == branch }
    }

    /// Saves once typing pauses. Waiting edits to another file are saved first.
    func saveSoon(_ draft: Draft) {
        if let pending, Self.fileName(pending) != Self.fileName(draft) { flush() }
        pending = draft
        timer?.cancel()
        timer = Task {
            try? await Task.sleep(for: .seconds(0.5))
            if !Task.isCancelled { flush() }
        }
    }

    /// Saves edits still waiting for a pause in typing.
    func flush() {
        if let pending { save(pending) }
    }

    /// Text equal to what was loaded is not a draft, so saving it removes the file.
    func save(_ draft: Draft) {
        update(draft, to: draft.text == draft.base ? nil : draft)
    }

    func remove(_ draft: Draft) {
        update(draft, to: nil)
    }

    func removeAll() {
        (pending, open, drafts, unsaved, unreadable) = (nil, nil, [:], [], [])
        do {
            if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
            writeError = nil
        } catch {
            writeError = error.localizedDescription
        }
    }

    private func update(_ draft: Draft, to new: Draft?) {
        let name = Self.fileName(draft)
        if let pending, Self.fileName(pending) == name { self.pending = nil }
        drafts[name] = new
        unsaved.insert(name)
        // Earlier failures get another try too.
        var failure: String?
        for name in unsaved {
            do {
                try write(name)
                unsaved.remove(name)
            } catch {
                failure = error.localizedDescription
            }
        }
        writeError = failure
    }

    /// Makes the file on disk match `drafts[name]`.
    private func write(_ name: String) throws {
        let files = FileManager.default, url = directory.appending(path: name)
        if unreadable.contains(name) {   // move it aside instead of replacing what may be someone's work
            try files.moveItem(at: url, to: url.appendingPathExtension("\(UUID().uuidString).unreadable"))
            unreadable.remove(name)
        }
        if let draft = drafts[name] {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(draft).write(to: url, options: .atomic)
        } else if files.fileExists(atPath: url.path) {
            try files.removeItem(at: url)
        }
    }

    private static func fileName(_ draft: Draft) -> String { fileName(draft.source, draft.branch, draft.path) }

    /// A hash, because a path can hold slashes and be longer than a file name may be. Git allows no NUL in names.
    private static func fileName(_ key: String...) -> String {
        SHA256.hash(data: Data(key.joined(separator: "\0").utf8)).map { String(format: "%02x", $0) }.joined() + ".json"
    }
}
