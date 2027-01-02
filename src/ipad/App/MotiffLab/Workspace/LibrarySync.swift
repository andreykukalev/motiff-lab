import Foundation

/// The library's projects online (0014, #335, version 0.2): one sync pass of the pieces here with the player's other
/// devices and what it resolved, the projects saved online that are not here, Get it here, and a piece deleted here and
/// online. The one owner of that state (moved out of the library's screen, v2.0 stage 0): the screen shows it and asks for
/// a pass at launch, back in the app, after the piece changes, on sign-in and when saving online is turned on (spec
/// library-on-call, the lead's decision 1). Signed out, offline or when the API cannot be reached there are none, and
/// nothing is said: the library is about the projects on this iPad. Here, in the folder that knows every feature, because
/// it composes the account, the library and the recognition. No words: a previous copy's title is the interface's
/// (`copyTitle`).
@MainActor
final class LibrarySync: ObservableObject {
    /// What the last listing of the player's projects online came to.
    enum Kept: Equatable, Sendable {
        /// Not asked yet, or signed out.
        case unknown
        /// Offline, or the API did not answer.
        case unreachable
        /// The sign-in has run out: nothing can be asked before «Войдите снова».
        case signInExpired
        /// So many are saved online, as listed then.
        case pieces(Int, listed: Date)

        /// What to show while this is not known: the `last` listing, if there was one. An expired sign-in is said.
        func shown(last: (count: Int, listed: Date)?) -> Kept {
            guard self == .unknown || self == .unreachable, let last else { return self }
            return .pieces(last.count, listed: last.listed)
        }
    }

    /// How long to wait before the API is asked again while nothing has come from it, the last again and again, in seconds.
    private static let waits: [Double] = [5, 10, 20, 30]

    /// How many projects are saved online (Settings, canvas B-97).
    @Published private(set) var kept = Kept.unknown
    /// The projects saved online that are not on this iPad (#335); none while signed out or offline.
    @Published private(set) var online: [OnlineProject] = []
    /// A pass is under way: another waits for the next ask.
    @Published private(set) var syncing = false
    /// How many pieces stay on this iPad because the free account's room online is full (0025 section 8).
    @Published private(set) var overQuota = 0
    /// The ids of the pieces that stay on this iPad because they are too large to be kept online.
    @Published private(set) var tooLarge: Set<String> = []
    /// The pieces a pass resolved with a conflict (v1.6 c-17b), until the player hides them (E-sync-4).
    @Published private(set) var conflicts: [SyncConflict] = []

    /// The title of the previous copy a pass keeps beside a piece, by when it was made, "{0}" standing for the piece's
    /// title (`CloudSync.copyTitle`).
    private let copyTitle: @Sendable (Date) -> String
    /// The library's stack, which goes online too (`syncStack`).
    private let stack: (any SharedStackStore)?

    init(stack: (any SharedStackStore)? = nil, copyTitle: @escaping @Sendable (Date) -> String) {
        self.stack = stack
        self.copyTitle = copyTitle
    }

    /// The stack of pieces alone (`StackSync`, 0054): with every pass, and soon after the musician changed it.
    func syncStack(_ account: Account, syncOn: Bool) async {
        guard syncOn, account.player != nil, let stack else { return }
        await StackSync(online: account.online, store: stack, folder: account.environment.projectsFolder, account: account.accountId).run()
    }

    /// One sync pass (version 0.2) while saving online is on (`syncOn`) and no pass runs, then the projects saved online
    /// whose id is still in no project file here (0014), such as one deleted here; none while signed out, offline or when
    /// the API cannot be reached, and then nothing is said.
    func refresh(_ account: Account, _ library: LibraryModel, syncOn: Bool) async {
        guard account.player != nil else {
            online = []
            kept = .unknown
            return
        }
        let signedIn = account.accountId
        if syncOn && !syncing {
            syncing = true
            // One environment for the whole pass: its folder, its records and its servers (the requests stop on a switch).
            let environment = account.environment
            // The library's playlists file goes with the pieces (v1.7 p-4); the pieces' old playlists are moved into it
            // whenever they come, before or after a pass (`PlaylistsRecord.move`).
            let playlists = PlaylistsRecord.of(environment.projectsFolder)
            // The piece on screen or sounding and the one being opened are left to their screen (spec library-on-call, decision 1).
            let inUse: @MainActor () -> Set<String> = { Set([library.held.inUse(library.piece)?.lastPathComponent, RecognitionQueue.shared.open].compactMap { $0 }) }
            let outcome = await CloudSync(online: account.online, folder: environment.projectsFolder, recordsURL: environment.syncRecordsURL, account: signedIn, playlists: playlists, inUse: inUse, copyTitle: copyTitle).run()
            syncing = false
            // Switched meanwhile, or another account signed in: the pass stopped, and what is chosen now gets one of its own.
            guard environment == account.environment, signedIn == account.accountId else {
                if outcome.changed { await library.reload() }
                return await refresh(account, library, syncOn: syncOn)
            }
            overQuota = outcome.overQuota
            tooLarge = outcome.tooLarge
            // Kept until the player hides them or a later pass resolves others (E-sync-4).
            if !outcome.conflicts.isEmpty { conflicts = outcome.conflicts }
            // The pass may have written the playlists file: it is read again with the pieces, or alone.
            if outcome.changed { await library.reload() } else { await library.reloadPlaylists() }
            await syncStack(account, syncOn: syncOn)
        }
        let listing = await account.online.listing()
        // Another account signed in meanwhile asks for its own.
        guard signedIn == account.accountId else { return }
        // Everything was cleared from another device (`TestReset`; the pass above then sent nothing): Test's library here
        // goes too, and the library reads itself again (`account.libraryCleared`).
        if let stamp = listing?.resetDue, TestLibrary.applyReset(account, stamp: stamp) {
            kept = .unknown
            library.showProblem(.clearedElsewhere)
            return
        }
        kept = listing.map { Kept.pieces($0.projects.count, listed: Date()) } ?? (account.signInExpired ? .signInExpired : .unreachable)
        if case .pieces(let count, let listed) = kept { account.lastAnswers.keep(pieces: count, listed: listed) }
        let listed = listing?.projects ?? []
        // A piece deleted here whose online copy is still to go is not offered to get back (E-sync-2).
        online = CloudSync.offered(listed, here: Set(library.summaries.values.compactMap(\.id)), recordsURL: account.environment.syncRecordsURL)
    }

    /// While the account is on the screen: what the API has not answered yet, the plan and the pieces saved online, is asked
    /// again by itself until it does (#1389). Ends with the task, once all is known, and where only a sign-in helps.
    func askUntilAnswered(_ account: Account, _ library: LibraryModel, syncOn: Bool) async {
        await account.refreshIfMissing()
        for turn in 0... {
            let listed: () -> Bool = { if case .pieces = self.kept { true } else { false } }
            if syncOn, !syncing, !listed(), !Task.isCancelled {
                // A task of its own: the pass goes on when the screen closes.
                await Task { await refresh(account, library, syncOn: syncOn) }.value
            }
            guard account.player != nil, !account.signInExpired, !account.planAnswered || syncOn && !listed() else { return }
            guard (try? await Task.sleep(for: .seconds(Self.waits[min(turn, Self.waits.count - 1)]))) != nil, account.player != nil else { return }
            await account.refreshIfMissing()
        }
    }

    /// The library's Delete, of one piece or several at once (2.0's «Выбрать»): each piece's file goes here, and its online
    /// copy is marked to go with the one pass started after them (the 1.6 plan's decision 14), unless it changed online
    /// since (decision 26). A file that would not go stays, marked for nothing. `gone` is called once each file has
    /// gone or stayed and the marks are written, before the pass (the piece on the screen leaves it then).
    func deleteHereAndOnline(_ urls: [URL], _ account: Account, _ library: LibraryModel, syncOn: Bool, gone: @escaping @MainActor () -> Void = {}) {
        let ids = urls.map { library.summaries[$0]?.id }
        let records = account.environment.syncRecordsURL
        Task {
            for (url, id) in zip(urls, ids) {
                // Its file goes, and it goes from the playlists (v1.7 p-4), before the pass that sends both.
                await library.delete(url)
                guard let id, library.summaries[url] == nil else { continue }
                CloudSync.markDeletedHere(id, recordsURL: records)
            }
            gone()
            await self.refresh(account, library, syncOn: syncOn)
        }
    }

    /// Get it here (#335): downloads a project saved online as a new project file, which the library opens.
    func getHere(_ project: OnlineProject, _ account: Account, _ library: LibraryModel) async {
        await library.openDownloaded {
            let kept = await account.online.keep(project)
            if case .success = kept { online.removeAll { $0.id == project.id } }
            return kept
        }
    }

    /// Every piece saved online that is not here kept here («Загрузить сохранённые онлайн», B-99; «Скачать», B-97, B-161),
    /// then the library read again and the pieces online listed again: `online` is what did not come. False when some did
    /// not (E-account-2).
    @discardableResult
    func getAllHere(_ account: Account, _ library: LibraryModel, syncOn: Bool) async -> Bool {
        let signedIn = account.accountId
        var left: [OnlineProject] = []
        for project in online {
            if case .failure = await account.online.keep(project) { left.append(project) }
        }
        await library.reload()
        await refresh(account, library, syncOn: syncOn)
        // No connection any more, so nothing was listed: those that did not come are still known, and can be asked for again.
        if signedIn == account.accountId, kept == .unreachable || kept == .signInExpired { online = left }
        return left.isEmpty
    }

    /// How many pieces here may have changes of another device online that are not here (`OnlineEdits`); nil when that
    /// cannot be told.
    func editedElsewhere(_ account: Account, _ library: LibraryModel) async -> Int? {
        await OnlineEdits(online: account.online, recordsURL: account.environment.syncRecordsURL, account: account.accountId)
            .notTaken(here: Dictionary(library.summaries.compactMap { file, summary in summary.id.map { ($0, file) } }, uniquingKeysWith: { first, _ in first }))
    }

    /// The conflicts' lines hidden by the player (E-sync-4).
    func hideConflicts() {
        conflicts = []
    }

    /// Another environment, or the Test library cleared: nothing of the one before is carried over.
    func forget() {
        online = []
        kept = .unknown
        overQuota = 0
        tooLarge = []
        conflicts = []
    }

    /// A previous copy's title in `text`'s words, «{0} (прежняя копия, 11.11.2026, 20:40)», "{0}" standing for the
    /// piece's title.
    static func copyTitle(_ text: UIText) -> @Sendable (Date) -> String {
        let previous = text.format("sync.previousCopy", "{0}", "%@")
        let language = text.language
        return { made in previous.replacingOccurrences(of: "%@", with: when(made, language: language)) }
    }

    /// "11.11.2026, 20:40" in the interface's language, for a previous copy's title.
    nonisolated private static func when(_ date: Date, language: String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language)
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
