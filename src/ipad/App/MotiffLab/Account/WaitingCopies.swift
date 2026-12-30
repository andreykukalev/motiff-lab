import Foundation

/// This iPad's copies that wait for an update (docs/project-file.md, "Sync"; E-sync-9): a piece changed here meets a copy
/// a later build saved online, which takes its place read-only, and what was changed here cannot go into that file yet. No
/// second piece is made of it (test 34 of 2026-12-29): the copy is kept here with the one both last agreed on, and once
/// this build reads the later file as its own the next pass merges the two (`CloudSync.settle`). One pair of files per
/// project beside the environment's records, in a folder named after them (`sync-waiting`, `sync-test-waiting`).
struct WaitingCopies {
    /// The environment's records (`SyncRecords.url`).
    let records: URL

    /// A copy that can join its piece: the piece's file here is of a version this build saves.
    struct Due {
        let id: String
        let url: URL
        let title: String
    }

    static func folder(for records: URL) -> URL {
        records.deletingLastPathComponent().appendingPathComponent(records.deletingPathExtension().lastPathComponent + "-waiting", isDirectory: true)
    }

    func has(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: url(id).path)
    }

    /// Keeps the copy, saved here at the time given; false when it could not be, or when one waits already: that one is
    /// never written over.
    func keep(_ file: String, saved: Date, base: String?, for id: String) -> Bool {
        guard !has(id) else { return false }
        let files = FileManager.default
        do {
            try files.createDirectory(at: Self.folder(for: records), withIntermediateDirectories: true)
            if let base { try Data(base.utf8).write(to: url(id, part: ".base"), options: .atomic) }
            try Data(file.utf8).write(to: url(id), options: .atomic)
            // When it was saved decides whose value stays where both changed the same.
            try files.setAttributes([.modificationDate: saved], ofItemAtPath: url(id).path)
            return true
        } catch {
            drop(id)
            return false
        }
    }

    func drop(_ id: String) {
        for file in [url(id), url(id, part: ".base")] { try? FileManager.default.removeItem(at: file) }
    }

    /// The copies whose piece in `folder` this build now saves; the folder is read only while a copy waits.
    func due(in folder: URL) async -> [Due] {
        guard let kept = try? FileManager.default.contentsOfDirectory(atPath: Self.folder(for: records).path), !kept.isEmpty else { return [] }
        var due: [Due] = []
        for entry in ProjectFiles.list(in: folder) {
            guard let summary = await PieceSummary.read(entry.url), let id = summary.id, !summary.readOnly, has(id), !due.contains(where: { $0.id == id })
            else { continue }
            due.append(Due(id: id, url: entry.url, title: summary.title ?? id))
        }
        return due
    }

    /// `project.resolve`'s request, as if the piece's file had just been fetched, and that file as it was read for it: only
    /// one still the same may be written over with the answer.
    func request(for copy: Due, copyTitle: String) -> (fields: [String: Any], piece: String)? {
        let files = FileManager.default
        guard let data = try? Data(contentsOf: copy.url), let piece = String(data: data, encoding: .utf8),
              let written = (try? files.attributesOfItem(atPath: copy.url.path))?[.modificationDate] as? Date,
              let waiting = try? String(contentsOf: url(copy.id), encoding: .utf8),
              let saved = (try? files.attributesOfItem(atPath: url(copy.id).path))?[.modificationDate] as? Date
        else { return nil }
        // Unchanged here since it came, the piece was saved when its online copy was, not when the pass wrote it.
        let record = SyncRecords.load(from: records)[copy.id]
        let came = record?.hash == CloudSync.hash(data) ? record?.savedAt : nil
        var fields: [String: Any] = [
            "here": waiting, "savedHere": CloudSync.iso(saved), "online": piece, "savedOnline": came ?? CloudSync.iso(written),
            "copyTitle": copyTitle, "sendsFile": true,
        ]
        if let base = try? String(contentsOf: url(copy.id, part: ".base"), encoding: .utf8) { fields["base"] = base }
        return (fields, piece)
    }

    private func url(_ id: String, part: String = "") -> URL {
        Self.folder(for: records).appendingPathComponent(ProjectFiles.safe(id) + part + ".json")
    }
}
