import Foundation

/// Why the PDF of a piece that is only a PDF could not be read on this iPad (version 0.5).
enum AwayReason: Error, Equatable, Sendable {
    /// This iPad has no link to it: the PDF is on another device, or in a folder not linked here.
    case elsewhere
    /// The linked file is not where the link points: perhaps the folder was reorganised.
    case missing
    /// The provider cannot be reached and the file is not on the iPad.
    case offline
    /// iOS no longer lets the app into the folder the file is in: its bookmark did not open.
    case folderLost(String)
    /// The file there is another one now: its fingerprint is not the piece's PDF's.
    case changed
    case unreadable

    /// The PDF is not on this iPad, so the piece's screen says where it is and takes it again (canvas PD-03); a file that is
    /// there and only cannot be read now is told of in the library.
    var isAway: Bool {
        switch self {
        case .elsewhere, .missing, .folderLost, .changed: true
        case .offline, .unreadable: false
        }
    }

    /// One line on why the file could not be read.
    func text(_ text: UIText) -> String {
        switch self {
        case .missing: text["folderImport.missingTitle"] + ". " + text["folderImport.missingLine"]
        case .offline: text["folderImport.offlineTitle"]
        case .folderLost(let place): text.format("folderImport.folderLostLine", place)
        case .changed: text["originals.changed"]
        case .elsewhere: text["folderImport.awayTitle"]
        case .unreadable: text["originals.unreadable"]
        }
    }
}

/// The PDF of a piece read where it lies, with what the facade's `open` takes with it.
struct AwayFound: Sendable {
    let data: Data
    /// The piece's project file, as text.
    let project: String
    let fileName: String
}

/// A piece with no notes whose PDF is not in its project file (version 0.5): kept by link in a folder the player imported
/// (`kept: "link"`), or synced from another device without its PDF (PR #463). The library lists it; opening it reads the
/// PDF where this iPad links it — through the folder's bookmark and the path inside it, else the file's own bookmark —
/// checks its fingerprint and opens it with the facade's `open` and its `pdf`. Nothing is written where the file lies.
enum AwayPdf {
    /// Whether the summary is of such a piece: no notes, no PDF in the file, and a PDF described.
    static func isAway(_ summary: PieceSummary?) -> Bool {
        guard let summary, !summary.hasNotes, !summary.document else { return false }
        return summary.originals.contains(where: \.isDocument)
    }

    /// The piece's PDF read through this iPad's link to it, checked by fingerprint, with the project file to open it by.
    /// `reading` reads the file; the check of PDFs gives one that downloads nothing (`LinkedFile.readHere`).
    static func read(
        _ url: URL, _ summary: PieceSummary, links: URL = OriginalLinks.folder, folders: URL = ImportFolders.root,
        reading: (URL) async -> Result<Data, LinkProblem> = { await LinkedFile.read($0) }
    ) async -> Result<AwayFound, AwayReason> {
        guard let project = summary.id, let original = summary.originals.first(where: \.isDocument),
              let link = OriginalLinks.load(project: project, original: original.id, in: links) else { return .failure(.elsewhere) }
        guard let file = try? String(contentsOf: url, encoding: .utf8) else { return .failure(.unreadable) }
        let read = await bytes(link, folders: folders, reading: reading)
        switch read {
        case .failure(let reason):
            if reason == .offline, let kept = KeptCopies.data(project: project, sha256: link.sha256) {
                return .success(AwayFound(data: kept, project: file, fileName: original.fileName))
            }
            return .failure(reason)
        case .success(let data):
            guard CloudSync.hash(data) == (original.sha256 ?? link.sha256) else { return .failure(.changed) }
            return .success(AwayFound(data: data, project: file, fileName: original.fileName))
        }
    }

    /// The PDF of a piece without notes as `PdfReader` opens it: its project file, or the PDF read where this iPad links it.
    static func document(
        _ url: URL, _ summary: PieceSummary, links: URL = OriginalLinks.folder, folders: URL = ImportFolders.root,
        reading: (URL) async -> Result<Data, LinkProblem> = { await LinkedFile.read($0) }
    ) async -> Result<(name: String, data: Data), AwayReason> {
        if isAway(summary) {
            return await read(url, summary, links: links, folders: folders, reading: reading).map { ("score.pdf", $0.data) }
        }
        let data = await Task.detached(priority: .utility) { try? Data(contentsOf: url) }.value
        guard let data else { return .failure(.unreadable) }
        return .success((url.lastPathComponent, data))
    }

    /// The linked file's bytes: in its folder by its path there first, then by the file's own bookmark, which follows a
    /// file moved inside its provider.
    static func bytes(
        _ link: OriginalLink, folders: URL = ImportFolders.root,
        reading: (URL) async -> Result<Data, LinkProblem> = { await LinkedFile.read($0) }
    ) async -> Result<Data, AwayReason> {
        var reason = AwayReason.missing
        if let folder = ImportFolders.folder(link.folderId, in: folders), let path = link.path {
            let found = await FolderAccess.within(folder, root: folders) { root in
                await reading(FolderAccess.file(path, in: root))
            }
            switch found {
            case .success(.success(let data)): return .success(data)
            case .success(.failure(let problem)): reason = Self.reason(problem)
            case .failure(.offline): reason = .offline
            case .failure: reason = .folderLost(folder.place)
            }
            if reason == .offline { return .failure(reason) }
        }
        guard !link.bookmark.isEmpty, let target = LinkedFile.resolve(link.bookmark) else { return .failure(reason) }
        switch await reading(target.url) {
        case .success(let data): return .success(data)
        case .failure(let problem): return .failure(reason == .missing ? Self.reason(problem) : reason)
        }
    }

    static func reason(_ problem: LinkProblem) -> AwayReason {
        switch problem {
        case .missing: .missing
        case .offline: .offline
        case .unreadable: .unreadable
        }
    }

    /// «Привязать оригинал» for such a piece: a PDF the player picked in Files, read and checked against the piece's
    /// fingerprint. A PDF kept by link stays where it lies (this iPad keeps a bookmark of it; its piece is not changed);
    /// one kept in the file on another device opens and is kept in this iPad's file, a copy. The picked PDF may be downloaded
    /// first (`read`), so the piece's file is read after it: what changed in it meanwhile is not lost.
    static func relink(
        _ picked: URL, piece url: URL, _ summary: PieceSummary, links: URL = OriginalLinks.folder,
        read: (URL) async -> Result<Data, LinkProblem> = { await LinkedFile.read($0) }
    ) async -> Result<AwayFound, AwayReason> {
        guard let project = summary.id, let original = summary.originals.first(where: \.isDocument) else { return .failure(.unreadable) }
        let lent = picked.startAccessingSecurityScopedResource()
        defer { if lent { picked.stopAccessingSecurityScopedResource() } }
        let bookmark = try? LinkedFile.bookmark(of: picked)
        let data: Data
        switch await read(picked) {
        case .failure(let problem): return .failure(reason(problem))
        case .success(let bytes): data = bytes
        }
        let sha256 = CloudSync.hash(data)
        guard sha256 == original.sha256 else { return .failure(.changed) }
        guard let file = try? String(contentsOf: url, encoding: .utf8) else { return .failure(.unreadable) }
        if original.kept == "link", let bookmark {
            let attributes = LinkedFile.attributes(of: picked)
            let link = OriginalLink(bookmark: bookmark, fileName: picked.lastPathComponent, sha256: sha256, bytes: attributes.bytes, modified: attributes.modified, linkedAt: Date())
            OriginalLinks.save(link, project: project, original: original.id, in: links)
        }
        return .success(AwayFound(data: data, project: file, fileName: original.fileName))
    }
}

extension LibraryPdf {
    /// The PDF of a piece that is only a PDF; nil when its file describes none.
    static func of(_ summary: PieceSummary, links: URL = OriginalLinks.folder) -> LibraryPdf? {
        guard let original = summary.originals.first(where: \.isDocument) else { return nil }
        let isAway = AwayPdf.isAway(summary)
        let link = isAway ? summary.id.flatMap { OriginalLinks.load(project: $0, original: original.id, in: links) } : nil
        return LibraryPdf(content: original.sha256 ?? link?.sha256 ?? summary.id.map { "piece:" + $0 }, isAway: isAway && link?.changed != false)
    }
}

/// The facade's calls for a PDF kept by link in a folder, on piece 0: `library.linked` makes a new piece of it, and
/// `library.link` moves a piece's original to where it was found again (or takes a changed file the player said is it).
enum LibraryLink {
    /// The project file of a new piece whose PDF stays in the folder, held by this iPad; nil when music-core refused.
    static func create(fileName: String, folder: String, sha256: String, bytes: Int64, pages: Int?) async -> String? {
        var request: [String: Any] = [
            "fileName": fileName, "folder": folder, "sha256": sha256, "bytes": bytes,
            "device": "ipad", "now": ISO8601DateFormatter().string(from: Date()),
        ]
        if let pages, pages > 0 { request["pages"] = pages }
        return await call(.libraryLinked, request)
    }

    /// The project file with its PDF at `folder`/`fileName`; with `changed`, the fingerprint, size and pages of a changed
    /// file the player confirmed. Nothing else of the piece changes.
    static func move(_ file: String, folder: String, fileName: String, changed: (sha256: String, bytes: Int64, pages: Int?)? = nil) async -> String? {
        var request: [String: Any] = ["file": file, "original": OriginalEntry.documentId, "folder": folder, "fileName": fileName]
        if let changed {
            request["sha256"] = changed.sha256
            request["bytes"] = changed.bytes
            if let pages = changed.pages, pages > 0 { request["pages"] = pages }
        }
        return await call(.libraryLink, request)
    }

    private static func call(_ name: PieceCore.NoPiece, _ request: [String: Any]) async -> String? {
        let json = facadeRequest(request)
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(name, json) }
        guard let object = facadeObject(answer), object["error"] == nil else { return nil }
        return object["file"] as? String
    }
}

/// A piece that is only a PDF, touched in the library, whose PDF could not be read, and why: its screen says where the file
/// is and takes it again (canvas PD-03, `AwayReason.isAway`), or the library tells of it.
struct AwayPrompt: Identifiable {
    let url: URL
    let summary: PieceSummary
    let title: String
    let reason: AwayReason
    var id: URL { url }
    /// The PDF as the piece describes it.
    var pdf: OriginalEntry? { summary.originals.first(where: \.isDocument) }

    /// «Найти файл»: the file picked, when it is the piece's PDF by its fingerprint, opens the piece on its screen, and a
    /// PDF kept in the piece on another device is kept in its file here too; else why it is not taken. Nothing once the
    /// piece's screen was left while the file was read: another piece may be open, or this one deleted.
    @MainActor
    func find(
        _ picked: URL, in library: LibraryModel, links: URL = OriginalLinks.folder,
        read: (URL) async -> Result<Data, LinkProblem> = { await LinkedFile.read($0) }
    ) async -> AwayReason? {
        let taken = await AwayPdf.relink(picked, piece: url, summary, links: links, read: read)
        guard library.away?.url == url else { return nil }
        switch taken {
        case .failure(let reason): return reason
        case .success(let found):
            await library.openFound(url, found, title: (library.summaries[url] ?? summary).playersTitle)
            guard let piece = library.piece, piece.file == url else {
                library.showProblem(nil)
                return .unreadable
            }
            library.away = nil
            try? await ProjectFiles.save(piece: piece.id, to: url)
            return nil
        }
    }
}
