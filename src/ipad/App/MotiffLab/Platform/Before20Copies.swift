import Foundation

/// The copy of each project file as a build before 2.0 left it (project file 24 or earlier), kept once, before 2.0 saves
/// the piece for the first time (Andrei's answer 3 of 22.12.2026; docs/project-file.md, "The copy of a file from before
/// 2.0"): 2.0 writes project file 25, which converts the phrases (decision record 0043) and which no build of 1.x opens.
/// The copies lie beside the project files, in the folder "Before 2.0" of the projects folder: the Files app shows them,
/// so the musician can take one back by hand; the library never lists them (it reads the folder's own files only), the
/// sync never sends them, and a copy that is there is never written again.
enum Before20Copies {
    static let folderName = "Before 2.0"

    /// The first project file version 2.0 writes (music-core's `ProjectFile.Version`): a file of an earlier one is 1.x's.
    static let firstVersion = 25

    /// Where the copies of the project files of `projects` lie.
    static func folder(in projects: URL) -> URL {
        projects.appendingPathComponent(folderName, isDirectory: true)
    }

    /// Copies every project file of `projects` that a build before 2.0 wrote and that has no copy yet. Called before
    /// anything here can write a project file: each time the library lists the folder (`LibraryModel.reload`, the first
    /// thing at launch) and at the start of a sync pass (`CloudSync.run`). Off the caller's actor (nonisolated and
    /// async): for a file with a copy it only asks whether the copy exists, for another it reads the file's head.
    static func keepAll(in projects: URL) async {
        for entry in ProjectFiles.list(in: projects) { keep(entry.url) }
    }

    /// Copies the project file when a build before 2.0 wrote it and no copy of that name exists; whether it did. The
    /// copy is made by the file system (a clone on the iPad, so it takes no room until one of the two changes).
    @discardableResult
    static func keep(_ file: URL) -> Bool {
        let copy = folder(in: file.deletingLastPathComponent()).appendingPathComponent(file.lastPathComponent)
        let files = FileManager.default
        guard !files.fileExists(atPath: copy.path), isBefore20(file) else { return false }
        do {
            try files.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.copyItem(at: file, to: copy)
            return true
        } catch {
            return false
        }
    }

    /// Whether the file's "version" is before `firstVersion`, read from the file's head, where music-core writes it
    /// (after "format"). A head that names no version counts as before: a copy too many harms nothing.
    static func isBefore20(_ file: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return false }
        defer { try? handle.close() }
        let head = String(decoding: (try? handle.read(upToCount: 1024)) ?? Data(), as: UTF8.self)
        guard let found = head.range(of: #""version"\s*:\s*\d+"#, options: .regularExpression),
              let version = Int(head[found].filter(\.isNumber))
        else { return true }
        return version < firstVersion
    }
}
