import Foundation

/// One row of the file tree. `children` is nil for files, so `List(children:)` shows no disclosure on them.
struct FileNode: Hashable, Identifiable {
    let name: String
    let path: String
    var children: [FileNode]?
    var id: String { path }

    /// Nests flat file paths ("a/b.swift") into folders; folders first, each level sorted like Finder.
    static func tree(_ paths: [String], in parent: String = "") -> [FileNode] {
        var files: [FileNode] = []
        var folders: [String: [String]] = [:]
        for p in paths {
            if let slash = p.firstIndex(of: "/") {
                folders[String(p[..<slash]), default: []].append(String(p[p.index(after: slash)...]))
            } else {
                files.append(FileNode(name: p, path: parent + p))
            }
        }
        let dirs = folders.map { FileNode(name: $0.key, path: parent + $0.key, children: tree($0.value, in: parent + $0.key + "/")) }
        let byName = { (a: FileNode, b: FileNode) in a.name.localizedStandardCompare(b.name) == .orderedAscending }
        return dirs.sorted(by: byName) + files.sorted(by: byName)
    }
}
