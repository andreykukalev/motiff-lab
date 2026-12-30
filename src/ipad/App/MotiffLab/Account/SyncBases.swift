import Foundation

/// The copy of each synced piece that this iPad and the online copy last agreed on (v1.6 c-17b, 0026 S5): the copy it sent
/// last (`project.online`'s, without the PDF) or fetched last, the base `project.resolve` merges two changed copies
/// against, so that what one side removed since goes and the marks on a PDF's pages merge mark by mark. One file per project
/// beside the environment's records, in a folder named after them (`sync-bases` for sync.json, `sync-test-bases` for
/// sync-test.json), kept only while the piece has a record.
enum SyncBases {
    static func folder(for records: URL) -> URL {
        records.deletingLastPathComponent().appendingPathComponent(records.deletingPathExtension().lastPathComponent + "-bases", isDirectory: true)
    }

    static func has(_ id: String, records: URL) -> Bool {
        FileManager.default.fileExists(atPath: url(id, records: records).path)
    }

    static func load(_ id: String, records: URL) -> String? {
        try? String(contentsOf: url(id, records: records), encoding: .utf8)
    }

    static func save(_ file: String, for id: String, records: URL) {
        try? FileManager.default.createDirectory(at: folder(for: records), withIntermediateDirectories: true)
        try? Data(file.utf8).write(to: url(id, records: records), options: .atomic)
    }

    /// Removes the bases of the pieces with no record left (deleted online, forgotten, joined into another).
    static func prune(keeping ids: [String], records: URL) {
        let folder = folder(for: records)
        let kept = Set(ids.map { url($0, records: records).lastPathComponent })
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where !kept.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
    }

    private static func url(_ id: String, records: URL) -> URL {
        folder(for: records).appendingPathComponent(ProjectFiles.safe(id) + ".json")
    }
}
