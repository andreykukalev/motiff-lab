import Foundation

/// One of the library's own files beside its project files (the playlists, `PlaylistsRecord`; the own observations,
/// `ObservationsRecord`; the labels' words, `LabelWordsRecord`): read as text, changed by music-core and written over only while it is still the text the
/// change was made from. A file that cannot be read as text is damaged: it is never edited nor written over.
@MainActor
struct LibraryFile {
    /// The stack's file (`Library/PieceStackFile`), named here for the clearing of Test's library (`TestLibrary`).
    nonisolated static let stackName = ".Stack.json"

    let url: URL

    /// What is here: no file, the file as text and when it was saved, or a file that cannot be read as text (damaged).
    enum Here {
        case absent
        case file(text: String, saved: Date)
        case unreadable
    }

    func here() -> Here {
        guard FileManager.default.fileExists(atPath: url.path) else { return .absent }
        guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { return .unreadable }
        let saved = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
        return .file(text: text, saved: saved)
    }

    /// Whether the file here is still `text` (nil: there is none); never one that cannot be read.
    func holds(_ text: String?) -> Bool {
        switch here() {
        case .absent: text == nil
        case .file(let here, _): here == text
        case .unreadable: false
        }
    }

    func write(_ text: String) -> Bool {
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// One change by music-core (`core`, given `fields` and the file here as `file`; without it while there is none): the
    /// file it answers is written in the place of the one it was given, only while that is still the one here; a file
    /// written meanwhile (the sync's, another edit's) is changed again, so neither is lost. An answer `writes` turns down
    /// is given back with nothing written. Nil when the file cannot be read or written, is a later build's or music-core
    /// refused.
    func change(
        _ fields: [String: Any], writes: ([String: Any]) -> Bool = { _ in true }, by core: ([String: Any]) async -> [String: Any]?
    ) async -> [String: Any]? {
        for _ in 0..<3 {
            let before: String?
            switch here() {
            case .absent: before = nil
            case .file(let text, _): before = text
            case .unreadable: return nil
            }
            var request = fields
            if let before { request["file"] = before }
            guard let answer = await core(request), let after = answer["file"] as? String else { return nil }
            guard writes(answer) else { return answer }
            guard holds(before) else { continue }
            return after == before || write(after) ? answer : nil
        }
        return nil
    }
}
