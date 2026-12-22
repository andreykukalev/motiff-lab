import Foundation

/// The library's playlists file as the library read it last (E-playlists-6): its playlists can be changed; it is a later
/// build's, shown and never changed here; or it cannot be read, so none is shown and nothing is changed.
enum PlaylistsFileState: Equatable, Sendable {
    case readable, laterBuild, damaged
}

/// The one quiet line about the playlists (E-playlists-6): the file here cannot be read, is a later build's, or the copy
/// online is a later build's.
enum PlaylistsNotice: Equatable, Sendable {
    case damaged, laterBuild, newerOnline
}

/// Why a step of the library did not work, for the line under its header.
enum LibraryProblem: Equatable, Sendable {
    /// A file that would not go (E-library-5): its piece's title.
    case deleteFailed(title: String)
    /// An edit of the playlists file failed.
    case playlistsFailed
    /// Everything was cleared from another device (`TestReset`).
    case clearedElsewhere
    /// A project saved online did not come.
    case notDownloaded(OnlineFailure)
    /// A project file could not be saved, read or changed.
    case project(ProjectError)
    /// A piece did not open.
    case opening(EngraveError)
    /// What the system said (a file that could not be read, the file chooser's error).
    case said(String)

    /// A step's error: a project file's own, else the system's words.
    static func of(_ error: Error) -> LibraryProblem {
        (error as? ProjectError).map(LibraryProblem.project) ?? .said(error.localizedDescription)
    }
}

/// The library's model (W2.12, ADR 0031): the project files in the environment's folder and what music-core reads from
/// each, the shelf made from them (its pieces, composers, tags and playlists, the search and filters, the tab and the
/// composer or playlist picked on it), and the piece on screen. It is the one owner of opening a piece, whatever asks
/// (a line, Add piece, Files, the example, a piece saved online, a screen's PDF | Notes), and of deleting one. The screen
/// (`Workspace/PolkaLibrary`) shows it and composes it with the account, the imports and the Reference. Since v1.7 (p-4)
/// the playlists are the library's playlists file (`PlaylistsRecord`), into which it moves the pieces' playlists of
/// earlier builds and which it edits through music-core (`LibraryPlaylists.swift`).
@MainActor
final class LibraryModel: ObservableObject {
    /// Where the tab shown last is kept on the device.
    static let tabKey = "library.tab"

    @Published private(set) var projects: [ProjectFiles.Entry] = []
    @Published private(set) var summaries: [URL: PieceSummary] = [:]
    /// The pieces made from the project files and their summaries, with the library's composers, tags and playlists
    /// (version 0.2).
    @Published private(set) var entries: [LibraryEntry] = []
    @Published private(set) var composers: [String] = []
    @Published private(set) var tags: [String] = []
    /// The tags from the one on most pieces down (`LibraryShelf.tagsByUse`), for the column's four most used.
    @Published private(set) var tagsByUse: [String] = []
    /// The names of the playlists that have a piece here, for the filter.
    @Published private(set) var playlists: [String] = []
    /// The library's playlists, as its playlists file holds them, in the file's order (an empty one too).
    @Published private(set) var shelfPlaylists: [ShelfPlaylist] = []
    /// The playlists file as it was read last (E-playlists-6): only a readable one offers to change it.
    @Published private(set) var playlistsFile = PlaylistsFileState.readable
    /// The playlists online were saved by a later build (the sync's `playlistsNewerOnline`): one quiet line says so.
    @Published var playlistsNewerOnline = false
    @Published var query = LibraryQuery()
    /// The tab shown last, kept on the device; each starts from A.
    @Published var tab: LibraryTab {
        didSet {
            guard tab != oldValue else { return }
            defaults.set(tab.rawValue, forKey: Self.tabKey)
            picked = nil
            query.sort = .title
            query.ascending = true
        }
    }
    /// The playlist picked on its tab. It opens in the player's own order (v1.7 p-4); the list of playlists goes back to the
    /// order from A.
    @Published var picked: LibraryGroup? {
        didSet {
            guard tab == .playlists, picked?.playlist != oldValue?.playlist else { return }
            query.sort = picked == nil ? .title : .own
            query.ascending = true
        }
    }
    /// The piece on screen; nil while the library shows (Back sets it so). The library's recognition is told its file
    /// here, the one place, so the batch never writes the notes of the piece on screen: the screen saves it as it closes.
    /// Here too, the one place, `pieceLeft` is called as the piece gives way to the library or to another piece in its
    /// place (the collage's «Открыть»), never to its other view or itself opened again (`OpenPiece.isSamePiece`); and the
    /// piece goes first in the pieces opened last (`recent`), in the view it shows.
    @Published var piece: OpenPiece? {
        didSet {
            opened(piece?.file)
            if let oldValue, piece.map({ !$0.isSamePiece(as: oldValue) }) ?? true { pieceLeft() }
            if let piece, let file = piece.file { rememberOpened(file, pdf: piece.isDocument) }
        }
    }
    /// The pieces opened last on this iPad in the environment's folder, the last first (`RecentPieces`): the piece the app
    /// opens on and «Продолжить».
    @Published private(set) var recent: [RecentPiece] = []
    /// The folder `recent` was read for: another environment's folder reads its own.
    private var recentFolder: URL?
    /// A piece whose PDF could not be read where it lies (version 0.5), and what can be done.
    @Published var away: AwayPrompt?
    @Published private(set) var failure: LibraryProblem?
    /// A piece is being opened: the library waits for it.
    @Published private(set) var opening = false

    /// The interface's language: the shelf's order, and the language music-core opens a piece in.
    let language: String
    private let folder: () -> URL
    private let defaults: UserDefaults
    /// How a project file is removed from the folder.
    private let remove: (URL) throws -> Void
    /// The library's recognition is told the file open on screen, so it never writes the notes under it.
    private let opened: @MainActor (URL?) -> Void
    /// The piece on screen has left it (`piece`): sight-reading is off for the next (`PageViewModel.pieceClosed`).
    private let pieceLeft: @MainActor () -> Void
    /// The summaries with each piece's drafts counted (the line's mark, v1.13), read again only for a file whose bytes changed.
    private let summaryCache = ProjectFileCache<PieceSummary> { await PieceSummary.read($0, drafts: true) }
    private var reloads = 0

    init(
        language: String,
        folder: @escaping () -> URL = { ProjectFiles.folder },
        defaults: UserDefaults = .standard,
        remove: @escaping (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) },
        opened: @escaping @MainActor (URL?) -> Void = { _ in },
        pieceLeft: @escaping @MainActor () -> Void = {}
    ) {
        self.language = language
        self.folder = folder
        self.defaults = defaults
        self.remove = remove
        self.opened = opened
        self.pieceLeft = pieceLeft
        tab = defaults.string(forKey: Self.tabKey).flatMap(LibraryTab.init(rawValue:)) ?? .all
        let shown = folder()
        recentFolder = shown
        recent = RecentPieces.load(shown, from: defaults)
    }

    /// A line under the library's header: why a step did not work, or nil.
    func showProblem(_ problem: LibraryProblem?) {
        failure = problem
    }

    // MARK: - The shelf

    /// The projects in the folder, and what music-core reads from each; only the newest reload writes what it read. The
    /// pieces' playlists of earlier builds are moved into the playlists file, each piece once (`PlaylistsRecord.move`: all
    /// the first time, then any read later still naming them); then the playlists are read again. Before anything, each
    /// file a build before 2.0 wrote is copied aside, once (`Before20Copies`): the library lists a file before any step
    /// here can save it.
    func reload() async {
        reloads += 1
        let mine = reloads
        let folder = folder()
        await Before20Copies.keepAll(in: folder)
        projects = ProjectFiles.list(in: folder)
        readRecent(for: folder)
        let read = await summaryCache.values(projects.map(\.url))
        guard mine == reloads else { return }
        summaries = read
        await PlaylistsRecord.of(folder).move(movedPlaylists(read))
        await reloadPlaylists()
    }

    /// The playlists file of the library's folder, every edit's way in.
    var playlistsRecord: PlaylistsRecord { PlaylistsRecord.of(folder()) }

    /// Every piece with the playlists its file names (`metadata.playlists`, written by builds before 1.7), in the order the
    /// library lists them (from A by title), for the move into the playlists file; none when no piece names one.
    private func movedPlaylists(_ read: [URL: PieceSummary]) -> [(id: String, formerIds: [String], playlists: [String])] {
        guard read.values.contains(where: { !$0.playlists.isEmpty }) else { return [] }
        let lines = projects.map { LibraryEntry.of($0, read[$0.url]) }
        return LibraryShelf.apply(lines, LibraryQuery(), locale: Locale(identifier: language))
            .compactMap { line in read[line.url].flatMap { summary in summary.id.map { (id: $0, formerIds: summary.formerIds, playlists: summary.playlists) } } }
    }

    /// Reads the library's playlists file again (after an edit here, or a sync pass that may have written it), puts a piece
    /// known by another id before back under its id now (`playlists.rekey`), and shelves the pieces again.
    func reloadPlaylists() async {
        let record = playlistsRecord
        guard let read = await record.playlists() else {
            shelfPlaylists = []
            playlistsFile = .damaged
            return shelve()
        }
        shelfPlaylists = read.playlists
        playlistsFile = read.readOnly ? .laterBuild : .readable
        let held = Set(read.playlists.flatMap(\.pieces))
        let rekeyed: [[String: Any]] = summaries.values.compactMap { summary in
            guard let id = summary.id, summary.formerIds.contains(where: held.contains) else { return nil }
            return ["id": id, "formerIds": summary.formerIds]
        }
        if !rekeyed.isEmpty, !read.readOnly, case .done(let playlists, _) = await record.edit(.playlistsRekey, ["pieces": rekeyed]) {
            shelfPlaylists = playlists
        }
        shelve()
    }

    /// The one quiet line about the playlists (E-playlists-6), or nil: the file here cannot be read, is a later build's, or
    /// the copy online is a later build's.
    var playlistsNotice: PlaylistsNotice? {
        switch playlistsFile {
        case .damaged: .damaged
        case .laterBuild: .laterBuild
        case .readable: playlistsNewerOnline ? .newerOnline : nil
        }
    }

    /// The playlists after an edit: kept and shown when it was done.
    func edited(_ edit: PlaylistsEdit) -> PlaylistsEdit {
        if case .done(let playlists, _) = edit {
            shelfPlaylists = playlists
            shelve()
        }
        return edit
    }

    /// The projects on the shelf: one card per piece. A PDF piece whose notes were read into a piece of their own between
    /// 2026-11-05 and 2026-11-07 is reached from those notes by PDF | Notes (testing item 16).
    private var shelved: [ProjectFiles.Entry] {
        let readFrom = Set(summaries.values.compactMap(\.readFrom))
        return projects.filter { entry in
            guard let summary = summaries[entry.url], !summary.hasNotes, let id = summary.id else { return true }
            return !readFrom.contains(id)
        }
    }

    /// The pieces made again from the project files, their summaries and the playlists file; a composer, tag or playlist
    /// no piece has any more stops filtering, and a playlist picked is shown as it is now (an empty one stays, one deleted
    /// goes back to the list).
    private func shelve() {
        let locale = Locale(identifier: language)
        let names = playlistNames
        entries = shelved.map { LibraryEntry.of($0, summaries[$0.url], playlists: summaries[$0.url]?.id.flatMap { names[$0] } ?? []) }
        composers = LibraryShelf.composers(entries, locale: locale)
        tags = LibraryShelf.tags(entries, locale: locale)
        tagsByUse = LibraryShelf.tagsByUse(entries, locale: locale)
        playlists = LibraryShelf.playlists(entries, locale: locale)
        query = LibraryShelf.kept(query, composers: composers, tags: tags, playlists: playlists)
        if let shown = picked {
            picked = shown.playlist.flatMap { id in shelfPlaylists.first { $0.id == id } }.map { LibraryGroup.of($0, entries) }
        }
    }

    /// The playlists each piece is on, by its project id, in the file's order.
    var playlistNames: [String: [String]] {
        var names: [String: [String]] = [:]
        for playlist in shelfPlaylists {
            for piece in playlist.pieces where !(names[piece]?.contains(playlist.name) ?? false) { names[piece, default: []].append(playlist.name) }
        }
        return names
    }

    /// Deletes a piece's project file and takes its line off the shelf: the one way a piece is deleted. A file that could
    /// not be removed keeps its line, and the library says why (one already gone is taken off as deleted; E-library-5).
    /// A piece no file here holds any more goes from every playlist (`playlists.forget`); its pieces stay on the others,
    /// and its takes and conversations with the assistant go from this iPad (`TakesStore`, `ConversationFiles`).
    func delete(_ url: URL) async {
        do {
            try remove(url)
        } catch {
            if FileManager.default.fileExists(atPath: url.path) {
                let title = entries.first { $0.url == url }?.title ?? ProjectFiles.title(of: url.lastPathComponent)
                failure = .deleteFailed(title: title)
                return
            }
        }
        let id = summaries[url]?.id
        projects.removeAll { $0.url == url }
        summaries[url] = nil
        forgetRecent([url.lastPathComponent])
        shelve()
        guard let id, !summaries.values.contains(where: { $0.id == id }) else { return }
        // What only this iPad keeps of a piece no file here holds any more goes with it (brief 4.9.6, 4.14.5).
        let (takes, conversations) = (TakesStore.standard, ConversationFiles.standard)
        Task.detached(priority: .utility) { takes.removeAll(of: id); conversations.removeAll(of: id) }
        guard playlistNames[id] != nil else { return }
        let forgotten = await playlistsRecord.edit(.playlistsForget, ["pieces": [id]])
        _ = edited(forgotten)
    }

    /// A title or composer typed on a piece's line while choosing: written into the project file as the properties do.
    func rename(_ entry: LibraryEntry, _ field: String, to value: String) async {
        do {
            try await PieceDetailsFile.set(entry.url, field, to: LibraryShelf.clean(value))
            await reload()
        } catch {
            failure = .of(error)
        }
    }

    // MARK: - The pieces opened last

    /// «Продолжить» (spec library-on-call §3): the pieces opened last that are on the shelf, without the one on screen.
    var continuing: [ContinueItem] {
        RecentPieces.continuing(recent, entries: entries, open: piece?.file)
    }

    /// The piece the app opens on (spec library-on-call §1): the one opened last on this iPad whose file is still in the
    /// folder; nil when there is none, and the library shows.
    var lastPiece: RecentPiece? {
        let files = Set(projects.map(\.url.lastPathComponent))
        return recent.first { files.contains($0.file) }
    }

    /// Opens the piece opened last where it was left, in the view it showed (its PDF at the page it was left on, else as
    /// the library opens it); false when there is none or it did not open.
    func reopenLast() async -> Bool {
        guard let last = lastPiece else { return false }
        let url = folder().appendingPathComponent(last.file)
        if last.pdf, let summary = summaries[url], summary.hasNotes {
            let page = summary.id.map { defaults.integer(forKey: ViewStates.pdfPageKey($0)) } ?? 0
            await openFile(url, at: .page(max(1, page)))
        } else {
            await openProject(url)
        }
        return piece != nil
    }

    /// The pieces opened last of the environment's folder, as the library reads the folder: read again when the folder is
    /// another (Settings' environment); those whose file has gone (synced away, the Test library cleared) are dropped, with
    /// their pictures. A folder read empty drops nothing (`lastPiece` asks for the file anyway): one that could not be read
    /// for a moment does not lose the list.
    private func readRecent(for folder: URL) {
        if recentFolder != folder {
            recentFolder = folder
            recent = RecentPieces.load(folder, from: defaults)
        }
        guard !projects.isEmpty else { return }
        let files = Set(projects.map(\.url.lastPathComponent))
        forgetRecent(recent.map(\.file).filter { !files.contains($0) })
    }

    /// The piece in `file` opened now, first in the pieces opened last.
    private func rememberOpened(_ file: URL, pdf: Bool) {
        guard file.deletingLastPathComponent().lastPathComponent == folder().lastPathComponent else { return }
        recent = RecentPieces.opening(file.lastPathComponent, pdf: pdf, at: Date(), in: recent)
        RecentPieces.save(recent, folder(), to: defaults)
    }

    /// Pieces deleted or gone leave the pieces opened last, and their pictures and memo lines go (the lead's decision 3).
    private func forgetRecent(_ files: [String]) {
        let gone = Set(files)
        PieceMemoLines.forget(gone, folder: folder(), in: defaults)
        guard recent.contains(where: { gone.contains($0.file) }) else { return }
        let folder = folder()
        recent.removeAll { gone.contains($0.file) }
        RecentPieces.save(recent, folder, to: defaults)
        for file in gone { PiecePictures.remove(file, folder: folder) }
    }

    // MARK: - Opening a piece

    /// One opening at a time, whatever asks (#582 item 2; the UI review's «three guards for one switch»): `opening` from
    /// the ask until the piece is on screen or the step has failed, and an ask meanwhile does nothing. The screens' own
    /// hand-over only keeps their save before they ask (E-library-4).
    private func openOnce(_ step: () async -> Void) async {
        guard !opening else { return }
        opening = true
        defer { opening = false }
        await step()
    }

    /// A file picked in Files (or Add piece's project file): one in the library's folder opens as that project; another is
    /// lent to the app only while it reads it, and the piece becomes a project file here.
    func open(_ result: Result<URL, Error>) async {
        await openOnce {
            switch result {
            case .failure(let error):
                failure = .said(error.localizedDescription)
            case .success(let url):
                if ProjectFiles.isInFolder(url, folder: folder()) {
                    await project(url)
                    return
                }
                let lent = url.startAccessingSecurityScopedResource()
                defer { if lent { url.stopAccessingSecurityScopedResource() } }
                do {
                    let data = try Data(contentsOf: url)
                    let language = self.language
                    let name = url.lastPathComponent
                    let original = ProjectFiles.isProject(name) ? data : nil
                    await show(saveNew: true, original: original) { await OpenPiece.open(fileName: name, data: data, language: language) }
                } catch {
                    failure = .said(error.localizedDescription)
                }
            }
        }
    }

    /// A piece the app carries (v1.17, «Начать с классики»; Für Elise, the example, is one): added as an ordinary piece of
    /// the library, titled in the interface's language with its composer and the tag «Классика», and opened; a copy already
    /// here, made on this iPad or synced from another, opens instead, as the player left it (E-starter-3). `tag` is the
    /// interface's word for «Классика».
    func openStarter(_ starter: StarterPiece, tag: String) async {
        let language = self.language
        await openOnce {
            if let existing = copy(of: starter) { return await project(existing) }
            await show(saveNew: true) { await OpenPiece.starter(starter, language: language, tag: tag) }
        }
    }

    /// The copy of a piece the app carries that the library holds, the first on the shelf; nil when there is none
    /// (`PieceSummary.isCopy`: a piece deleted, or one only online, is none).
    func copy(of starter: StarterPiece) -> URL? {
        guard let bytes = starter.bytes else { return nil }
        return entries.first { summaries[$0.url]?.isCopy(of: starter.file, bytes: bytes) ?? false }?.url
    }

    /// Get it here (#335): a project saved online downloaded as a new project file and opened, from then on an ordinary
    /// project on this iPad. A failed download says so in one line and leaves the library as it was.
    func openDownloaded(_ download: () async -> Result<URL, OnlineFailure>) async {
        await openOnce {
            failure = nil
            switch await download() {
            case .success(let url):
                await project(url)
            case .failure(let error):
                failure = .notDownloaded(error)
            }
        }
    }

    /// Opens a project in the folder where it was left (`project`).
    func openProject(_ url: URL) async {
        await openOnce { await project(url) }
    }

    /// A piece that is only a PDF, opened with its PDF found where it lies (`showFound`).
    func openFound(_ url: URL, _ found: AwayFound, title: String?) async {
        await openOnce { await showFound(url, found, title: title) }
    }

    /// PDF | Notes (0023): the piece's other view replaces it, at the page or place given. The screen has saved the piece.
    /// Only the screen shown asks, and only once at a time (#582 item 2): a second press while the first was still opening
    /// opened the piece twice, the second time closing in music-core the piece the first had just put on screen.
    func switchView(from current: OpenPiece, to landing: Landing) async {
        guard piece?.id == current.id else { return }
        // A PDF kept in the piece since it was opened is in its own file: the PDF view of the same piece.
        guard let file = current.other?.file ?? current.file else { return }
        await openFile(file, at: landing)
    }

    /// Opens a project file in the folder in place of the piece shown, at a page or place: at a page, a piece with notes and
    /// a PDF inside it opens in its PDF view.
    func openFile(_ file: URL, at landing: Landing) async {
        await openOnce {
            opened(file)
            // Not opened: the batch is told the piece still on screen (opened, `piece` tells it the new one).
            defer { opened(piece?.file) }
            do {
                let data = try Data(contentsOf: file)
                let language = self.language
                let asPdf = landing.page != nil
                await show(file: file, landing: landing) {
                    await OpenPiece.open(fileName: file.lastPathComponent, data: data, language: language, asPdf: asPdf)
                }
            } catch {
                failure = .said(error.localizedDescription)
            }
        }
    }

    /// Opens a project in the folder where it was left, titled as the player titled it in the library, if they did. A piece
    /// that is only a PDF whose PDF is not in its file (version 0.5) opens with the PDF read where this iPad links it, or
    /// says why it cannot and what can be done.
    private func project(_ url: URL) async {
        // Open for the batch before its file is read, so notes it writes meanwhile are not lost under the screen.
        opened(url)
        // Not opened: the batch is told the piece still on screen (opened, `piece` tells it the new one).
        defer { opened(piece?.file) }
        if let summary = summaries[url], AwayPdf.isAway(summary) {
            switch await AwayPdf.read(url, summary) {
            case .success(let found): await showFound(url, found, title: summary.playersTitle)
            case .failure(let reason): away = AwayPrompt(url: url, summary: summary, title: entries.first { $0.url == url }?.title ?? ProjectFiles.title(of: url.lastPathComponent), reason: reason)
            }
            return
        }
        do {
            let data = try Data(contentsOf: url)
            let language = self.language
            let title = summaries[url]?.playersTitle
            await show(file: url) { await OpenPiece.open(fileName: url.lastPathComponent, data: data, language: language, title: title) }
        } catch {
            failure = .said(error.localizedDescription)
        }
    }

    /// A piece that is only a PDF, opened with its PDF found where it lies; saved to its own file, which never takes a
    /// linked PDF's bytes.
    private func showFound(_ url: URL, _ found: AwayFound, title: String?) async {
        let language = self.language
        await show(file: url) { await OpenPiece.open(fileName: url.lastPathComponent, data: Data(found.project.utf8), language: language, title: title, pdf: found.data) }
    }

    /// A project file of an earlier build opened from Files names its playlists (`metadata.playlists`), which the copy saved
    /// here does not (v1.7 p-4): they go into the playlists file under the saved piece's id; when they cannot (the file
    /// there is damaged or a later build's), the file here becomes the one opened, as it came, so they are moved later.
    private func movePlaylists(of original: Data, savedTo url: URL) async {
        guard let earlier = await PieceSummary.read(original), !earlier.playlists.isEmpty, let id = await PieceSummary.read(url)?.id else { return }
        if await playlistsRecord.move([(id: id, formerIds: earlier.formerIds, playlists: earlier.playlists)]) { return }
        try? original.write(to: url, options: .atomic)
    }

    /// Opens a piece and shows its score: saved to its own project file, or as a new one in the folder named by the piece's
    /// title, the one its line shows (the player's, the score's, else the file's name; v1.5 r-2b), not by the file it came from.
    /// The playlists an `original` project file of an earlier build names go into the playlists file (`movePlaylists`).
    private func show(
        file: URL? = nil, saveNew: Bool = false, original: Data? = nil, landing: Landing? = nil, _ opener: () async -> Result<OpenPiece, EngraveError>
    ) async {
        failure = nil
        switch await opener() {
        case .success(var opened):
            if let file {
                opened.file = file
            } else if saveNew {
                let url = ProjectFiles.newURL(for: opened.title, in: folder())
                do {
                    try await ProjectFiles.save(piece: opened.id, to: url)
                    opened.file = url
                    if let original { await movePlaylists(of: original, savedTo: url) }
                } catch {
                    failure = .of(error)
                }
            }
            // A piece the library holds has only its own file read again, for its other view and family below; every project
            // is read again as its screen shows (PolkaLibraryRoot) and the library shows again, not before the screen: with
            // 201 pieces that took 0.2 s of the opening (speed run 49677843638). A piece new here is read with the rest.
            if !saveNew, let saved = opened.file { summaries[saved] = await summaryCache.value(saved) } else { await reload() }
            if let saved = opened.file {
                opened.other = OtherView.of(saved, own: opened.own, in: summaries)
                opened.family = PieceFamily.of(saved, in: summaries, playlists: playlistNames)
            }
            opened.landing = ViewStates.landing(landing, for: opened)
            // Closed only as its screen gives way: before, it was closed while the files were read and its screen stayed.
            if let earlier = piece { await ClosedPieces.close(earlier.id) }
            piece = opened
        case .failure(let error):
            failure = .opening(error)
        }
    }
}
