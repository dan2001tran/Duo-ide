import CryptoKit
import Foundation

/// The last good answer to each GitHub load, one JSON file per key, for reading without a network.
struct OfflineCache {
    var directory = URL.cachesDirectory.appending(path: "Offline")

    /// nil when there is no copy or it can't be read.
    func load<T: Decodable>(_ type: T.Type, for key: String) -> T? {
        try? JSONDecoder().decode(type, from: Data(contentsOf: file(key)))
    }

    // shortcut: writes on the caller's thread, move off the main actor if huge repo trees make loads stutter
    func save(_ value: some Encodable, for key: String) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: file(key), options: .atomic)
        } catch {
            try? FileManager.default.removeItem(at: file(key))   // after a commit, no copy beats the old text and sha
        }
    }

    func clear() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// Hashed, because paths can be longer than a file name may be and can differ only by case.
    func file(_ key: String) -> URL {
        directory.appending(path: SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined())
    }
}

/// GitHub couldn't be reached and there is no copy to show instead.
struct NotSavedError: LocalizedError {
    let what: String
    var errorDescription: String? { "\(what) isn't saved for offline, and GitHub can't be reached." }
}
