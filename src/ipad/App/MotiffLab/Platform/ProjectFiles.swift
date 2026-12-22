import Foundation

/// Projects are files on the device (decision record 0019 section 2.3): one `.motiff.json` project file per piece in
/// the app's Documents, shown in the Files app. music-core writes the file (`project.save`), so a project saved here
/// opens in the web app and back. Each server environment has its own folder (`ServerEnvironment.projectsFolder`):
/// Main's is Documents itself, Test's Documents/Test.
enum ProjectFiles {
    static let suffix = ".motiff.json"

    struct Entry: Identifiable, Hashable, Sendable {
        let url: URL
        let modified: Date
        var id: URL { url }
        /// The file's name without `.motiff.json`.
        var title: String { ProjectFiles.title(of: url.lastPathComponent) }
    }

    /// The folder of the environment the app works in now.
    static var folder: URL {
        EnvironmentSetup.current().projectsFolder
    }

    /// The projects in the folder, the most recently changed first.
    static func list(in folder: URL = folder) -> [Entry] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]
        )) ?? []
        return urls
            .filter { $0.lastPathComponent.lowercased().hasSuffix(suffix) }
            .map { url in
                Entry(url: url, modified: (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
            }
            .sorted { $0.modified > $1.modified }
    }

    static func isProject(_ fileName: String) -> Bool {
        fileName.lowercased().hasSuffix(suffix)
    }

    /// Whether the file is one of the folder's projects (then it is saved in place).
    static func isInFolder(_ url: URL, folder: URL = folder) -> Bool {
        url.deletingLastPathComponent().standardizedFileURL.path == folder.standardizedFileURL.path
    }

    static func title(of fileName: String) -> String {
        if isProject(fileName) {
            return String(fileName.dropLast(suffix.count))
        }
        return (fileName as NSString).deletingPathExtension
    }

    /// The most a new file's name takes before its number and `.motiff.json`, in bytes of UTF-8: the iPad's file system
    /// takes 255 a name, and a Russian letter is two of them, a Chinese one three, an emoji up to about thirty.
    static let nameBytes = 200

    /// A new file for a piece of this title, the work's title as the library shows it (v1.5 r-2b; the lead's a-2/2):
    /// "Title.motiff.json", or "Title 2.motiff.json" when that is taken (by any case or form of the letters the file system
    /// takes as the same). Its name is `fileName(for:)`.
    static func newURL(for title: String, in folder: URL = folder) -> URL {
        let base = fileName(for: title)
        var url = folder.appendingPathComponent(base + suffix)
        var number = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(base) \(number)\(suffix)")
            number += 1
        }
        return url
    }

    /// The name a piece of this title is saved under, before its number and `.motiff.json`: the characters a file name cannot
    /// hold made spaces, no dot first (a name that starts with one is hidden, and the library would not list the piece),
    /// at most `nameBytes` bytes cut between letters, never inside one; "Piece" when nothing is left.
    /// E-library-3.
    static func fileName(for title: String) -> String {
        let safe = title
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|").union(.newlines).union(.controlCharacters))
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        var base = ""
        var bytes = 0
        for letter in safe.drop(while: { $0 == "." || $0.isWhitespace }) {
            bytes += String(letter).utf8.count
            guard bytes <= nameBytes else { break }
            base.append(letter)
        }
        base = base.trimmingCharacters(in: .whitespaces)
        return base.isEmpty ? "Piece" : base
    }

    /// Asks music-core for the piece's project file and writes it, whole, to the url. The ask is queued in the caller's
    /// isolation, so it keeps its order with the caller's other calls (a change, then the save; the save, then the
    /// piece closed); the answer is read and the file written off the caller's actor (`write`). Nothing is written for
    /// a piece being deleted (`discard`).
    static func save(piece: Int32, to url: URL, now: Date = Date(), isolation: isolated (any Actor)? = #isolation) async throws {
        let request = "{\"now\": \"\(ISO8601DateFormatter().string(from: now))\"}"
        let text = await MusicCore.run { PieceCore(piece: piece).send(.projectSave, request) }
        try await write(text, of: piece, to: url)
    }

    /// music-core's answer to `project.save` written to the url, or its refusal thrown. Off the main actor: a nonisolated
    /// async function runs on the generic executor in the app's Swift 5 mode, so neither the reading of a project file of
    /// several MB nor its writing holds the screen.
    private static func write(_ text: String, of piece: Int32, to url: URL) async throws {
        if let failure = facadeObject(text), failure["error"] != nil {
            throw ProjectError.core(failure["message"] as? String, else: .notSaved)
        }
        try discarded.unlessHeld(piece) { try Data(text.utf8).write(to: url, options: .atomic) }
    }

    // MARK: - A piece deleted while it is open

    private static let discarded = PieceNumbers()

    /// The open piece is being deleted (`PolkaLibraryRoot.deleteOpen`): from here on `save(piece:to:)` writes no file
    /// for it, whoever asks (its screen as it goes, an edit, the app leaving), so its file is not written back once
    /// it has gone. A file being written now is written first. The piece's number is never another piece's
    /// (music-core counts them up), so the piece stays discarded until `keep`.
    static func discard(piece: Int32) {
        discarded.hold(piece, true)
    }

    /// The piece's file would not go: it is saved again as before.
    static func keep(piece: Int32) {
        discarded.hold(piece, false)
    }

    /// A piece just made in music-core saved to a new project file here, titled `title`, and closed again, for the library
    /// to open as any saved piece: photos of pages (`PhotoPiece`) or, since v1.1, a recording added (`RecordingPiece`).
    static func saveNew(piece: Int32, title: String) async -> Result<URL, ProjectError> {
        let url = newURL(for: title)
        let saved: Result<URL, ProjectError>
        do {
            try await save(piece: piece, to: url)
            saved = .success(url)
        } catch {
            saved = .failure((error as? ProjectError) ?? ProjectError(message: error.localizedDescription))
        }
        _ = await MusicCore.run { MusicCore.close(piece: piece) }
        return saved
    }
}

/// The numbers of the open pieces held from a step, behind a lock: the step and the holding never overlap, on any thread.
private final class PieceNumbers: @unchecked Sendable {
    private let lock = NSLock()
    private var held: Set<Int32> = []

    func hold(_ piece: Int32, _ on: Bool) {
        lock.lock()
        defer { lock.unlock() }
        if on { held.insert(piece) } else { held.remove(piece) }
    }

    /// Runs `step` unless the piece is held; a holding asked meanwhile waits for it.
    func unlessHeld(_ piece: Int32, _ step: () throws -> Void) rethrows {
        lock.lock()
        defer { lock.unlock() }
        if !held.contains(piece) { try step() }
    }
}

/// Why a project file could not be saved, read or changed: music-core's or the system's words, or a reason the app knows,
/// said in the interface's language (`message`).
struct ProjectError: Error, Equatable, Sendable {
    enum Reason: Equatable, Sendable {
        /// Words already said: music-core's refusal, the system's, or a caller's.
        case said(String)
        /// music-core did not write the project file and said nothing.
        case notSaved
        /// The file is no text music-core can read.
        case unreadable
        /// music-core gave no answer to read.
        case noAnswer
    }

    let reason: Reason

    init(_ reason: Reason) {
        self.reason = reason
    }

    /// Words already said, as they are.
    init(message: String) {
        self.init(.said(message))
    }

    /// What the player is told, in the interface's language.
    var message: String {
        let text = UIText.current
        switch reason {
        case .said(let words): return words
        case .notSaved: return text["opening.notSaved"]
        case .unreadable: return text["opening.unreadable"]
        case .noAnswer: return text["parts.pdf.failedNoWord"]
        }
    }

    /// music-core's words when it gave some, else the reason.
    static func core(_ words: String?, else reason: Reason) -> ProjectError {
        ProjectError(words.map(Reason.said) ?? reason)
    }
}

/// What a library card says of a piece, read by music-core from its project file (`project.summary`, facade contract 4).
struct PieceSummary: Equatable, Sendable {
    /// "imported", "scanned" or "transcribed".
    var origin: String
    var hasNotes: Bool
    /// The project's id, and when it was last opened (ISO 8601, as music-core writes it).
    var id: String?
    /// The ids the project was known by before it was re-keyed (project file 18, #317), for the playlists' sync (v1.7 p-3).
    var formerIds: [String] = []
    var lastOpened = ""
    /// For notes read from a PDF piece: that piece's id, and where each of its pages starts in the notes (PDF | Notes, 0023).
    var readFrom: String?
    var readFromPages: [Double] = []
    /// For a piece with notes and a PDF kept inside it: where each of the PDF's pages starts in the notes (contract 6).
    var documentPages: [Double] = []
    /// Whether the piece keeps a PDF.
    var document = false
    /// The title, composer, tags and playlists a line shows (contract 12): "titleFrom" is "player", "file" (the score names
    /// it) or "fileName"; "composerFrom" is "player" or "file", or nil when neither names one.
    var title: String?
    var titleFrom: String?
    var composer: String?
    var composerFrom: String?
    var tags: [String] = []
    /// The labels of приёмы on the piece's places (decision record 0044; "labels", left out by music-core when there are
    /// none), which the library gathers from every piece as it does the tags.
    var labels: [PlaceLabelEntry] = []
    /// The playlists a file of a build before 1.7 names (`metadata.playlists`), read only to move them into the library's
    /// playlists file, once a piece (`PlaylistsRecord.move`, v1.7 p-4); what a piece is on is that file's
    /// (`LibraryModel.playlistNames`).
    var playlists: [String] = []
    /// The piece's originals and where their bytes are (version 0.3, contract 12), for the library's line about one that
    /// is not here.
    var originals: [OriginalEntry] = []
    /// Where a piece made with «Пьесы в файле» is in its collection (version 0.4, within contract 12); nil for a piece of
    /// its own.
    var partOf: PartOfEntry?
    /// What the piece is known by on every device (version 0.6.1, #582 item 1; music-core's `SamePiece.Keys`, within
    /// contract 12): the fingerprints of the files it was made from, so a sync pass finds the projects that are one piece.
    var pieceKeys: [String] = []
    /// A project a newer version of Motiff Lab saved, opened read-only (project file 18, 0026 S6): music-core refuses to
    /// save it, so nothing here writes it, and the score says so in one line.
    var readOnly = false
    /// The piece has a guitar draft (v1.9 и-4, contract 17): the library's guitar badge and «Для гитары».
    var guitar = false
    /// The player's marks on the notes: ink, margin notes, highlights and fingers (contract 2's "marks"), for the library's
    /// mark (v1.13 library-cards).
    var marks = 0
    /// The piece's bookmarks (contract 2's "bookmarks"), for «Знакомство»'s piece never worked on (v1.15, `PieceIntro`).
    var bookmarks = 0
    /// The piece's drafts but its guitar drafts (which have their own mark), as `project.drafts` lists them; 0 for a summary
    /// read without them (`read(_:drafts:)`), for the library's mark (v1.13 library-cards).
    var drafts = 0
    /// When the piece was last opened, as its file says (`lastOpened`, written at each save on any device); nil when it
    /// cannot be read.
    var opened: Date?

    /// The title the player set in the library, if they did.
    var playersTitle: String? { titleFrom == "player" ? title : nil }

    /// The title a piece's line shows: the one the player set or the score names, else `fileTitle`, the file's name.
    func shownTitle(else fileTitle: String) -> String {
        titleFrom == "player" || titleFrom == "file" ? title ?? fileTitle : fileTitle
    }

    /// A piece that is only its recording, with no notes yet (v1.1, finding 29): no PDF here or described, and a recording.
    var isRecordingOnly: Bool {
        !hasNotes && !document && !originals.contains(where: \.isDocument) && originals.contains { $0.kind == "audio" }
    }

    /// The composer the player set in the library, if they did.
    var playersComposer: String? { composerFrom == "player" ? composer : nil }

    /// Whether the piece's notes were imported from a file the app carries, `fileName` of `bytes` bytes, from no folder:
    /// the example piece or another of «Начать с классики» as the app gives it (E-first-5, E-starter-3). Known by the
    /// file's name and size (music-core gives the imported file's length, no fingerprint), so a copy made on another iPad
    /// is one too, and the player's own file of the same name is not.
    func isCopy(of fileName: String, bytes: Int64) -> Bool {
        originals.contains { original in
            original.id == OriginalEntry.sourceFileId && original.fileName == fileName && original.folder == nil && original.bytes == bytes
        }
    }

    /// The summary in a facade answer: {"project": {…}}.
    init?(answer: String) {
        guard let object = facadeObject(answer), let project = object["project"] as? [String: Any] else { return nil }
        origin = project["origin"] as? String ?? "imported"
        hasNotes = project["hasNotes"] as? Bool ?? true
        id = project["id"] as? String
        formerIds = project["formerIds"] as? [String] ?? []
        lastOpened = project["lastOpened"] as? String ?? ""
        readFrom = project["readFrom"] as? String
        readFromPages = (project["readFromPages"] as? [NSNumber] ?? []).map(\.doubleValue)
        documentPages = (project["documentPages"] as? [NSNumber] ?? []).map(\.doubleValue)
        document = project["document"] as? Bool ?? false
        title = project["title"] as? String
        titleFrom = project["titleFrom"] as? String
        composer = project["composer"] as? String
        composerFrom = project["composerFrom"] as? String
        tags = project["tags"] as? [String] ?? []
        labels = PlaceLabelEntry.list(project["labels"])
        playlists = project["playlists"] as? [String] ?? []
        originals = OriginalEntry.list(project["originals"])
        partOf = PartOfEntry(project["partOf"])
        pieceKeys = project["pieceKeys"] as? [String] ?? []
        readOnly = project["readOnly"] as? Bool ?? false
        guitar = project["guitar"] as? Bool ?? false
        marks = (project["marks"] as? NSNumber)?.intValue ?? 0
        bookmarks = (project["bookmarks"] as? NSNumber)?.intValue ?? 0
        drafts = (object["drafts"] as? [[String: Any]])?.filter { $0["guitar"] == nil }.count ?? 0
        opened = VersionEntry.date(lastOpened)
    }

    /// Reads a project file's summary through music-core; nil when the file cannot be read.
    static func read(_ url: URL) async -> PieceSummary? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return await read(data)
    }

    /// Reads the summary of a project file's bytes through music-core; nil when they are not a project file it can read.
    /// With `drafts`, its drafts are counted too: `project.drafts`, which answers the same summary beside them, in one
    /// reading (the library's lines, v1.13 library-cards).
    static func read(_ data: Data, drafts: Bool = false) async -> PieceSummary? {
        guard let file = String(data: data, encoding: .utf8) else { return nil }
        let request = facadeRequest(["file": file])
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(drafts ? .projectDrafts : .projectSummary, request) }
        ProbeCounts.shared.mark("summary")
        return PieceSummary(answer: answer)
    }
}

/// What music-core read from each project file, kept by the file's bytes, so it is asked again only for the files that
/// changed since it last looked (core and iPad review v0.6.5, finding 6): a Back used to read every project in Documents
/// through music-core, one after another. The bytes are read off the main thread; a file whose details were written in
/// place keeps its date but not its bytes, so it is read again. `reading` is what is read: the library's summaries
/// (`PieceSummary.read`), the «В черновик» sheet's other pieces' drafts (v1.2, `OtherPieceDrafts`).
@MainActor
final class ProjectFileCache<Value: Sendable> {
    private let reading: @Sendable (Data) async -> Value?
    private var kept: [URL: (hash: String, value: Value)] = [:]

    init(reading: @escaping @Sendable (Data) async -> Value?) {
        self.reading = reading
    }

    /// What music-core read from the file, from what was kept while its bytes are the same.
    func value(_ url: URL) async -> Value? {
        let data = await Task.detached(priority: .userInitiated) { try? Data(contentsOf: url) }.value
        guard let data else {
            kept[url] = nil
            return nil
        }
        let hash = CloudSync.hash(data)
        if let known = kept[url], known.hash == hash { return known.value }
        guard let value = await reading(data) else {
            kept[url] = nil
            return nil
        }
        kept[url] = (hash, value)
        return value
    }

    /// What music-core read from these files, the ones it can read; the files no longer listed are forgotten.
    func values(_ urls: [URL]) async -> [URL: Value] {
        var read: [URL: Value] = [:]
        for url in urls {
            if let value = await value(url) { read[url] = value }
        }
        let listed = Set(urls)
        kept = kept.filter { listed.contains($0.key) }
        return read
    }
}

/// A piece's title, composer and tags as the player sets them in the library (version 0.2, facade contract 12):
/// `project.metadata` on piece 0 with the project file's text as "file", which music-core answers changed; the app writes
/// it back in place. A field sent as null is cleared, so the card shows what the file says again.
enum PieceDetailsFile {
    /// What the file itself says: its summary with the player's title and composer taken off, written nowhere.
    static func fromFile(_ url: URL) async -> PieceSummary? {
        (try? await change(url, ["title": NSNull(), "composer": NSNull()]))?.summary
    }

    /// Writes the player's title, composer and tags into the project file (its playlists are the library's playlists file
    /// since v1.7 p-4). The file keeps its date, so the piece keeps its place among the ones opened last. For a piece open
    /// on the screen (`open`, its number in music-core) they are set on the piece itself and its file is written from it,
    /// whole, with the date of the save as every save of an open piece: set in the file alone, the screen's next save of
    /// the piece would take them back. A file that could not be written then is thrown, and the open piece keeps the
    /// details for its next save.
    static func save(_ url: URL, open piece: Int32? = nil, title: String?, composer: String?, tags: [String]) async throws {
        let fields: [String: Any] = [
            "title": title.map { $0 as Any } ?? NSNull(),
            "composer": composer.map { $0 as Any } ?? NSNull(),
            "tags": tags,
        ]
        guard let piece else {
            let changed = try await change(url, fields)
            try write(changed.file, to: url)
            return
        }
        let request = facadeRequest(fields)
        let answer = await MusicCore.run { PieceCore(piece: piece).send(.projectMetadata, request) }
        if let failure = facadeObject(answer), failure["error"] != nil {
            throw ProjectError.core(FacadeAnswer.message(answer), else: .notSaved)
        }
        try await ProjectFiles.save(piece: piece, to: url)
    }

    /// Writes one field the player typed on the piece's line, "title" or "composer" (version 0.5.1, «Распознать ноты» for
    /// several pieces); the others stay as they are. Empty clears it, so the file's own shows again.
    static func set(_ url: URL, _ field: String, to value: String?) async throws {
        let changed = try await change(url, [field: value.map { $0 as Any } ?? NSNull()])
        try write(changed.file, to: url)
    }

    /// The project file written in place, keeping its date (also how `LabelFiles` writes the files of a label's edit).
    static func write(_ file: String, to url: URL) throws {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        try Data(file.utf8).write(to: url, options: .atomic)
        if let modified {
            try? FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        }
    }

    /// The project file at the url with the fields changed, as music-core answers it: its summary and its whole text.
    private static func change(_ url: URL, _ fields: [String: Any]) async throws -> (summary: PieceSummary, file: String) {
        let data = try Data(contentsOf: url)
        guard let file = String(data: data, encoding: .utf8) else {
            throw ProjectError(.unreadable)
        }
        var request = fields
        request["file"] = file
        let body = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.projectMetadata, body) }
        guard let object = facadeObject(answer), object["error"] == nil,
              let changed = object["file"] as? String, let summary = PieceSummary(answer: answer) else {
            throw ProjectError.core(FacadeAnswer.message(answer), else: .noAnswer)
        }
        return (summary, changed)
    }
}
