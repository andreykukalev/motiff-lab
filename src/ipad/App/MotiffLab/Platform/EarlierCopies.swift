import Foundation

/// The copy of each project file as an earlier build left it, kept once, before this build saves the piece in a version
/// that build cannot save (Andrei's answers of 22.12.2026, 25.12.2026 and 29.12.2026; docs/project-file.md, "The copies of earlier
/// files"). The copies lie beside the project files, in a folder of the projects folder for each such step: the Files app
/// shows them, so the musician can take one back by hand; the library never lists them (it reads the folder's own files
/// only), the sync never sends them, and a copy that is there is never written again.
enum EarlierCopies {
    /// A step of the file no earlier build saves.
    struct Step: Equatable {
        /// The folder its copies lie in.
        let folderName: String
        /// The first project file version of the step (music-core's `ProjectFile.Version`): a file of an earlier one is copied.
        let firstVersion: Int

        /// Where the copies of the project files of `projects` lie.
        func folder(in projects: URL) -> URL {
            projects.appendingPathComponent(folderName, isDirectory: true)
        }
    }

    /// Project file 25 converts the phrases (decision record 0043), and no build of 1.x opens it.
    static let before20 = Step(folderName: "Before 2.0", firstVersion: 25)

    /// Project file 27 keeps the lines and pages of the notes (decision record 0047): the builds before 1.28 open it only for reading.
    static let before128 = Step(folderName: "Before 1.28", firstVersion: 27)

    /// Project file 28 says where each phrase starts and ends (decision record 0048): the builds before 1.32 open it only for reading, or not at all.
    static let before132 = Step(folderName: "Before 1.32", firstVersion: 28)

    /// The steps in the order of their versions: a file goes to the folder of the first it is before.
    static let steps = [before20, before128, before132]

    /// Copies every project file of `projects` that an earlier build wrote and that has no copy yet. Called before
    /// anything here can write a project file: each time the library lists the folder (`LibraryModel.reload`, the first
    /// thing at launch) and at the start of a sync pass (`CloudSync.run`). Off the caller's actor (nonisolated and
    /// async): of a file it reads only the head.
    static func keepAll(in projects: URL) async {
        for entry in ProjectFiles.list(in: projects) { keep(entry.url) }
    }

    /// Copies the project file when an earlier build wrote it and its step's folder has no copy of that name; whether it
    /// did. The copy is made by the file system (a clone on the iPad, so it takes no room until one of the two changes).
    @discardableResult
    static func keep(_ file: URL) -> Bool {
        guard let step = step(of: file) else { return false }
        let copy = step.folder(in: file.deletingLastPathComponent()).appendingPathComponent(file.lastPathComponent)
        let files = FileManager.default
        guard !files.fileExists(atPath: copy.path) else { return false }
        do {
            try files.createDirectory(at: copy.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.copyItem(at: file, to: copy)
            return true
        } catch {
            return false
        }
    }

    /// The first step the file is before, by its "version" read from its head, where music-core writes it (after
    /// "format"); nil for a file of today's. A head that names no version is before them all: a copy too many harms nothing.
    static func step(of file: URL) -> Step? {
        guard let handle = try? FileHandle(forReadingFrom: file) else { return nil }
        defer { try? handle.close() }
        let head = String(decoding: (try? handle.read(upToCount: 1024)) ?? Data(), as: UTF8.self)
        guard let found = head.range(of: #""version"\s*:\s*\d+"#, options: .regularExpression),
              let version = Int(head[found].filter(\.isNumber))
        else { return steps.first }
        return steps.first { version < $0.firstVersion }
    }
}
