import CryptoKit
import Foundation

enum LocalFolderError: LocalizedError {
    case accessLapsed(String)
    case missing(String)
    case outside(String)
    case notAFile(String)

    var errorDescription: String? {
        switch self {
        case .accessLapsed(let name): "Duo IDE no longer has access to “\(name)”. Pick the folder again."
        case .missing(let name): "“\(name)” was moved or deleted. Pick the folder again."
        case .outside(let path): "“\(path)” is outside the open folder, so it can't be opened."
        case .notAFile(let path): "“\(path)” isn't a regular file, so it can't be opened."
        }
    }
}

/// A folder picked in the system folder picker, kept as a bookmark so it reopens after a relaunch.
struct LocalFolder: Codable, Hashable, Identifiable, Sendable {
    private(set) var id = UUID()        // survives renames and re-picks, so it can key drafts
    private(set) var name: String
    private(set) var path: String       // last known place; recognises a re-pick when the old bookmark is dead
    private var bookmark: Data

    /// `url` comes straight from the folder picker.
    init(picked url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        name = url.lastPathComponent
        path = try Self.realPath(url.path)
        bookmark = try url.bookmarkData()
    }

    /// Checks the folder still opens, and returns it with its current name, place and a renewed bookmark if stale.
    /// Persist the result with `remember`.
    @concurrent func refreshed() async throws -> LocalFolder {
        try await withAccess { url, root, stale in
            var folder = self
            folder.name = url.lastPathComponent
            folder.path = root
            if stale { folder.bookmark = try url.bookmarkData() }
            return folder
        }
    }

    // MARK: Recent folders

    private static let recentsKey = "localFolders"

    /// Most recent first.
    static func recents(in defaults: UserDefaults = .standard) -> [LocalFolder] {
        defaults.data(forKey: recentsKey).flatMap { try? JSONDecoder().decode([LocalFolder].self, from: $0) } ?? []
    }

    /// Puts `folder` first. A folder already in the list is replaced and keeps its id, so use the returned value.
    @discardableResult
    static func remember(_ folder: LocalFolder, in defaults: UserDefaults = .standard) throws -> LocalFolder {
        var folder = folder
        var list = recents(in: defaults)
        if let known = list.first(where: { $0.id == folder.id }) ?? list.first(where: { $0.path == folder.path }) {
            folder.id = known.id
        }
        list.removeAll { $0.id == folder.id || $0.path == folder.path }
        defaults.set(try JSONEncoder().encode([folder] + list), forKey: recentsKey)
        return folder
    }

    // MARK: Files

    /// Everything in the folder, recursively. `truncated` is true when it holds more than `limit` entries.
    @concurrent func tree(limit: Int = 20_000) async throws -> Tree {
        try await withAccess { _, root, _ in try Self.list(root, limit: limit) }
    }

    /// Same shape as GitHub's answer: base64 content, or encoding "none" (and here no sha) over 1 MB.
    @concurrent func read(_ path: String) async throws -> FileContent {
        try await withAccess { _, root, _ in
            let file = try Self.contained(root + "/" + path, in: root)
            func tooLarge(_ size: Int) -> FileContent? {
                size > 1 << 20 ? FileContent(path: path, sha: "", size: size, encoding: "none", content: "") : nil
            }
            // Before the coordinated read, which would download the whole file from iCloud just to refuse it.
            if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, let big = tooLarge(size) { return big }
            let data = try await Self.coordinate(.readingIntent(with: file)) { url in
                try Self.bytes(Self.contained(url.path, in: root))
            }
            return tooLarge(data.count) ?? FileContent(
                path: path, sha: Self.sha(data), size: data.count, encoding: "base64", content: data.base64EncodedString())
        }
    }

    /// Saves `text` and returns the new sha. Throws `APIError.conflict` if the file no longer matches `sha` or is gone.
    @concurrent func write(_ path: String, text: String, expecting sha: String) async throws -> String {
        try await withAccess { _, root, _ in
            do {
                let file = try Self.contained(root + "/" + path, in: root)
                let data = Data(text.utf8)
                // forMerging: other apps save their pending changes first, so the comparison sees them.
                try await Self.coordinate(.writingIntent(with: file, options: .forMerging)) { url in
                    let target = try Self.contained(url.path, in: root)
                    guard try Self.sha(Self.bytes(target)) == sha else { throw APIError.conflict }
                    try data.write(to: target, options: .atomic)   // a failed save leaves the old file whole
                }
                return Self.sha(data)
            } catch let error as CocoaError where error.isMissingFile {
                throw APIError.conflict
            }
        }
    }

    // MARK: Access and safety

    /// Runs `body` with the resolved URL, its real path and whether the bookmark is stale, while access is open.
    private func withAccess<T>(_ body: (URL, String, Bool) async throws -> T) async throws -> T {
        var stale = false
        let url: URL
        do {
            // By default iOS starts access while resolving, which nothing would balance.
            url = try URL(resolvingBookmarkData: bookmark, options: .withoutImplicitStartAccessing, bookmarkDataIsStale: &stale)
        } catch let error as CocoaError where error.isMissingFile {
            throw LocalFolderError.missing(name)
        } catch {
            throw LocalFolderError.accessLapsed(name)
        }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        // false also means "needs no grant" (the app's own folders), so opening the folder is the real test.
        guard let dir = opendir(url.path) else {
            throw errno == ENOENT ? LocalFolderError.missing(name) : .accessLapsed(name)
        }
        closedir(dir)
        return try await body(url, Self.realPath(url.path), stale)
    }

    // Not coordinated: a coordinated read of an iCloud folder can download everything in it.
    private static func list(_ root: String, limit: Int) throws -> Tree {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey]
        var entries: [TreeEntry] = []
        // The enumerator never follows links; returning true skips a subfolder that can't be read.
        let walker = FileManager.default.enumerator(
            at: URL(filePath: root, directoryHint: .isDirectory), includingPropertiesForKeys: Array(keys),
            options: .producesRelativePathURLs, errorHandler: { _, _ in true })
        while let url = walker?.nextObject() as? URL {
            try Task.checkCancellation()
            var name = url.lastPathComponent
            if [".git", "node_modules", ".DS_Store"].contains(name) {
                walker?.skipDescendants()
                continue
            }
            guard let values = try? url.resourceValues(forKeys: keys) else { continue }
            let isFolder = values.isDirectory == true
            if values.isSymbolicLink == true {
                // Links to files inside the folder are listed; links to folders could loop.
                guard let target = try? contained(url.path, in: root),
                      try target.resourceValues(forKeys: keys).isRegularFile == true else { continue }
            } else if !isFolder && values.isRegularFile != true {
                continue
            }
            // iCloud can leave ".name.icloud" in place of a file that isn't downloaded; reading "name" fetches it.
            if !isFolder, name.hasPrefix("."), name.hasSuffix(".icloud"), name.count > 8 {
                name = String(name.dropFirst().dropLast(7))
            }
            if entries.count == limit { return Tree(tree: entries, truncated: true) }
            let parent = (url.relativePath as NSString).deletingLastPathComponent
            entries.append(TreeEntry(path: parent.isEmpty ? name : parent + "/" + name, type: isFolder ? "tree" : "blob"))
        }
        return Tree(tree: entries, truncated: false)
    }

    /// `path` with links and ".." resolved, or an error if that lands outside `root` (itself a real path).
    private static func contained(_ path: String, in root: String) throws -> URL {
        let real: String
        do {
            real = try realPath(path)
        } catch let error as CocoaError where error.isMissingFile {
            // Deleted, or an iCloud file that isn't downloaded: check the folder it would be in.
            let path = path as NSString
            real = try realPath(path.deletingLastPathComponent) + "/" + path.lastPathComponent
        }
        let url = URL(filePath: real)
        guard url.pathComponents.starts(with: URL(filePath: root).pathComponents) else { throw LocalFolderError.outside(path) }
        return url
    }

    // realpath, because URL.resolvingSymlinksInPath drops "/private" only sometimes, which breaks comparisons.
    private static func realPath(_ path: String) throws -> String {
        guard let real = realpath(path, nil) else {
            if errno == ENOENT { throw CocoaError(.fileReadNoSuchFile) }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        defer { free(real) }
        return String(cString: real)
    }

    private static func bytes(_ url: URL) throws -> Data {
        // A pipe would block forever.
        guard try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw LocalFolderError.notAFile(url.lastPathComponent)
        }
        return try Data(contentsOf: url)
    }

    private static func sha(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// Waits for the file (iCloud may have to download it) without holding a thread, then runs `body` with its current URL.
    private static func coordinate<T: Sendable>(_ intent: NSFileAccessIntent, _ body: @escaping @Sendable (URL) throws -> T) async throws -> T {
        nonisolated(unsafe) let coordinator = NSFileCoordinator()   // cancel() is documented as callable from any thread
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                coordinator.coordinate(with: [intent], queue: OperationQueue()) { error in
                    continuation.resume(with: Result {
                        if let error { throw error }
                        return try body(intent.url)
                    })
                }
            }
        } onCancel: {
            coordinator.cancel()
        }
    }
}

private extension CocoaError {
    var isMissingFile: Bool { code == .fileReadNoSuchFile || code == .fileNoSuchFile }
}
