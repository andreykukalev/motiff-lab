import Foundation
import PDFKit

/// One piece of a batch sent to be recognised: its project file by name in the library's folder, its title and pages, and
/// what came of it.
struct RecognitionItem: Codable, Equatable, Identifiable, Sendable {
    enum State: String, Codable, Sendable {
        case queued, reading, done, failed
    }

    var file: String
    var title: String
    var pages: Int
    var state = State.queued
    /// Why its notes were not read, in the player's words.
    var reason: String?
    /// Its scan job on the server while it is read by one (version 1.3, decision record 0035 section 6): kept here, on the
    /// device, so a relaunch asks for the same job again; gone once the notes are saved.
    var job: ScanJobRecord?
    /// The pages no engine read, from 1: the notes have the others.
    var unread: [Int]?
    /// The PDF pages the notes have, in order, from 1 (v1.3 i-1b): where a page read again goes among them.
    var read: [Int]?

    var id: String { file }
}

/// What one piece's reading came to: the pages sent, those no engine read, the PDF pages the notes have, and why a page
/// read again was not put in (v1.3 i-1b).
struct RecognitionRead: Equatable {
    var pages = 0
    var unread: [Int] = []
    var read: [Int] = []
    var why: String?
}

/// How the batch follows one piece's scan job: the job kept from before, where a new one's id is kept, who hears its
/// state, whether it is still waited for, and when its readings may be fetched (once the piece is not open on screen).
struct RecognitionJob {
    var kept: ScanJobRecord?
    var keep: (ScanJobRecord) -> Void
    var hear: (ScanJobStatus) -> Void
    var wanted: () -> Bool
    var ready: () async -> Bool
}

/// «Распознать ноты» for several pieces at once (version 0.5, the approved screens import-ipad-4-consent.png and
/// import-ipad-5-status.png): the PDF-only pieces the player picked, sent one at a time to the scan server they agreed to
/// for the batch, the notes put into each same piece. Kept in Application Support after each piece, so it is paused,
/// stopped and carried on after a relaunch.
struct RecognitionBatch: Codable, Equatable, Sendable {
    var id = UUID().uuidString
    /// The scan server the player agreed to send these PDFs to.
    var address: String
    /// Motiff Lab's hosted server, with its daily limit of pages.
    var hosted: Bool
    var items: [RecognitionItem]
    var paused = false
    /// "limit", "offline", "signIn", "signInAgain", "needsPro" or "unreachable" when the app paused it.
    var stopped: String?
    var startedAt = Date()

    var done: Int { items.filter { $0.state == .done || $0.state == .failed }.count }
    var read: Int { items.filter { $0.state == .done }.count }
    var failed: Int { items.filter { $0.state == .failed }.count }
    var finished: Bool { !items.contains { $0.state == .queued || $0.state == .reading } }
    var pagesLeft: Int { items.filter { $0.state == .queued || $0.state == .reading }.reduce(0) { $0 + max(1, $1.pages) } }
}

/// The batch beside the folder import's records: `recognition.json`.
enum RecognitionStore {
    static func load(in root: URL = ImportFolders.root) -> RecognitionBatch? {
        guard let data = try? Data(contentsOf: root.appendingPathComponent("recognition.json")) else { return nil }
        return try? ImportFolders.decoder.decode(RecognitionBatch.self, from: data)
    }

    static func save(_ batch: RecognitionBatch?, in root: URL = ImportFolders.root) {
        let url = root.appendingPathComponent("recognition.json")
        guard let batch else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        if let data = try? ImportFolders.encoder.encode(batch) { try? data.write(to: url, options: .atomic) }
    }
}

/// Motiff Lab's hosted scan server reads 1000 pages a day for each player (Andrei, 2026-11-13; 100 before), counted on this
/// device by player and day (the player's own server has no limit).
enum DailyPages {
    static let limit = 1000
    /// About how long the scan server takes for a page, for the estimates shown.
    static let secondsPerPage = 30

    static func key(player: String, day: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: day)
        return String(format: "motiff.recognise.hosted.%@.%04d-%02d-%02d", player, parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func used(player: String, on day: Date = Date(), defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: key(player: player, day: day))
    }

    static func add(_ pages: Int, player: String, on day: Date = Date(), defaults: UserDefaults = .standard) {
        defaults.set(used(player: player, on: day, defaults: defaults) + pages, forKey: key(player: player, day: day))
    }

    /// About how long a batch takes, in minutes: half a minute a page, as the scan server reads.
    static func minutes(_ pages: Int) -> Int { max(1, (pages * secondsPerPage + 59) / 60) }
}

/// The words of the reasons the batch keeps with a piece it could not read (`RecognitionItem.reason`, kept as they were
/// said then: a scan's problem, `ScanProblem`, or why its PDF could not be read where it lies), which the interface hands
/// in (the old one through ImportWords.swift).
protocol RecognitionWords { func reason(_ problem: Error) -> String }

/// Why one piece's notes were not read, and whether the batch stops there for it (no connection, no sign-in, no Pro, the
/// server not answering).
struct RecognitionFailure: Error, Equatable {
    let reason: String
    var stop: String?
    /// The piece was opened on screen while its notes were read: they are not written, and it is read again once closed.
    var open = false
}

/// Runs the batch in the background of the library: one piece at a time, the batch kept after each, the library told to
/// read the piece again once its notes are in. A piece whose PDF is in a folder is read there, as opening it does.
@MainActor
final class RecognitionQueue: ObservableObject {
    static let shared = RecognitionQueue()

    @Published private(set) var batch: RecognitionBatch?
    @Published private(set) var running = false
    /// Grows as each piece is done, so the library reads its pieces again.
    @Published private(set) var revision = 0
    /// How far the piece being read is, by its project file's name (issue #479 item 10); nil between pieces.
    @Published private(set) var progress: (file: String, progress: ScanProgress)?
    /// The scan job of the piece being read, as its server last told it: its pages and their engines (version 1.3).
    @Published private(set) var job: (file: String, status: ScanJobStatus)?
    /// The piece whose notes are read and wait for its screen to let it go (`letGo`): its PDF says «Ноты готовы».
    @Published private(set) var awaiting: String?
    /// How long each page this batch read here took, from send to answer (v0.5.6, #533 section 1), for the time left.
    private(set) var measured: [Int] = []
    var account: Account?
    /// The interface's words for the reasons kept with the pieces (`reason`), handed in with `account`.
    var words: (any RecognitionWords)?
    var root = ImportFolders.root
    var links = OriginalLinks.folder
    var projects: () -> URL = { ProjectFiles.folder }
    var defaults = UserDefaults.standard
    /// What the scan jobs' requests go by: the app's session, a stub's in tests.
    var session = URLSession.shared
    private var restored = false
    /// The project file of the piece open on screen. The batch leaves it queued and never writes it: closing the screen
    /// saves the piece over anything written meanwhile. It is read once the screen closes.
    private(set) var open: String?
    /// The batch stopped only at the open piece, to go on once it closes.
    private var waiting = false
    /// The pieces whose screen saved them and let them go (`released`), so their notes need not wait for a closing save.
    private var letGoSaved: Set<String> = []
    /// After a relaunch, only the pieces whose scan job goes on on the server are followed, until «Продолжить».
    private var jobsOnly = false

    /// About how many minutes the batch's pages left take, from the pages timed so far, the piece being read's own among
    /// them; nil before the first page is back (v0.5.6, #533 section 1).
    var minutesLeft: Int? {
        guard let batch else { return nil }
        let current = progress?.progress
        // A scan job's server tells its own estimate (version 1.3).
        if let told = current?.told { return told }
        return ScanProgress.minutes(measured: measured + (current?.milliseconds ?? []), pagesLeft: batch.pagesLeft - (current?.done ?? 0))
    }

    /// A batch left unfinished when the app was closed, waiting for «Продолжить».
    var interrupted: Bool { batch.map { !$0.finished && !$0.paused } == true && !running }

    /// The piece being recognised while the batch is unfinished, paused or stopped too: the one being read, else the next
    /// waiting; nil when none is. One recognition at a time (Andrei, 2026-11-25): while there is one, «Распознать ноты» on a
    /// PDF, in Sources and in the library starts none; «Остановить» ends it.
    var busy: RecognitionItem? {
        guard let batch, !batch.finished else { return nil }
        return batch.items.first { $0.state == .reading } ?? batch.items.first { $0.state == .queued }
    }

    /// Reads the batch kept on the device, once, and starts following at once the pieces whose scan job goes on on the
    /// server (spec part 5: after a relaunch the app asks again); every other piece waits for «Продолжить», as before.
    func restoreAndFollowJobs() {
        guard !restored else { return }
        restored = true
        batch = RecognitionStore.load(in: root)
        for index in batch?.items.indices ?? 0..<0 where batch?.items[index].state == .reading {
            batch?.items[index].state = .queued
        }
        // A scan job goes on on the server while the app is closed: its state is asked again at once (spec part 5).
        if let batch, !batch.paused, batch.items.contains(where: { $0.job != nil && $0.state == .queued }) {
            jobsOnly = true
            Task { await run() }
        }
    }

    /// The pieces the player agreed to send to `address`: added to the batch going to the same server, else a new batch.
    func start(_ items: [RecognitionItem], address: URL, hosted: Bool) {
        if var current = batch, !current.finished, current.address == address.absoluteString {
            let known = Set(current.items.map(\.file))
            current.items += items.filter { !known.contains($0.file) }
            batch = current
        } else {
            batch = RecognitionBatch(address: address.absoluteString, hosted: hosted, items: items)
            measured = []
        }
        jobsOnly = false
        RecognitionStore.save(batch, in: root)
        Task { await run() }
    }

    /// A piece the folder import just added, when the player asked for its notes for the whole import.
    func append(_ url: URL, address: URL, hosted: Bool) async {
        guard let summary = await PieceSummary.read(url), !summary.hasNotes else { return }
        start([Self.item(url, summary)], address: address, hosted: hosted)
    }

    static func item(_ url: URL, _ summary: PieceSummary?) -> RecognitionItem {
        let pages = summary?.originals.first(where: \.isDocument)?.pages ?? summary?.documentPages.count ?? 1
        return RecognitionItem(file: url.lastPathComponent, title: summary?.title ?? ProjectFiles.title(of: url.lastPathComponent), pages: max(1, pages))
    }

    func pause() {
        batch?.paused = true
        RecognitionStore.save(batch, in: root)
    }

    /// «Войти» on a batch paused by an expired sign-in (v1.8 с-1): a token asked for first (the player may have signed in
    /// again in Settings; after a relaunch the account does not know yet that it expired), the sign-in page only when the
    /// sign-in is needed, then the batch goes on once it holds. No connection or a sign-in service that did not answer
    /// pauses the batch with that reason instead, «Продолжить» trying again.
    func signInAgainThenResume() async {
        guard let account, batch?.stopped == "signInAgain" else { return }
        var answer = AccessToken.signedOut
        if account.player != nil { answer = await account.tokenUpdatingSignIn(account.options?.scanScope ?? "") }
        switch answer {
        case .token: break
        case .signInAgain, .signedOut: await account.signIn()
        case .offline, .unavailable:
            batch?.stopped = ScanProblem(token: answer).flatMap(Self.stop)
            return RecognitionStore.save(batch, in: root)
        }
        if account.player != nil, !account.signInExpired { resume() }
    }

    func resume() {
        jobsOnly = false
        batch?.paused = false
        batch?.stopped = nil
        RecognitionStore.save(batch, in: root)
        Task { await run() }
    }

    /// «Повторить» for the pieces whose notes were not read: each sent again, as a new scan job when it is read by one.
    func retryFailed() {
        guard batch != nil else { return }
        for index in batch?.items.indices ?? 0..<0 where batch?.items[index].state == .failed {
            batch?.items[index].state = .queued
            batch?.items[index].reason = nil
            batch?.items[index].job = nil
        }
        resume()
    }

    /// «Повторить» on a piece's «стр. 3 не распознана» (v1.3 i-1b): only those pages are sent again, as a new scan job, and
    /// put into its notes; the piece keeps its notes meanwhile.
    func retryUnread(_ file: String) {
        guard let index = batch?.items.firstIndex(where: { $0.file == file && $0.state == .done && $0.unread != nil }) else { return }
        batch?.items[index].state = .queued
        batch?.items[index].job = nil
        batch?.items[index].reason = nil
        resume()
    }

    /// Stops: the pieces not read yet stay without notes; those read keep theirs. Their scan jobs are deleted on the server.
    func stop() {
        if let batch, let address = URL(string: batch.address), let account {
            let jobs = batch.items.compactMap(\.job)
            let target = ScanTarget(address: address, account: account)
            Task { for job in jobs { await ScanServer.deleteJob(job.id, to: target) } }
        }
        batch = nil
        measured = []
        RecognitionStore.save(nil, in: root)
        revision += 1
    }

    /// The piece open on screen, `file`, has been saved and its screen writes it no more (its «Открыть ноты», Andrei
    /// 2026-11-25): its notes may be written now. The screen then opens it again, which tells the queue as any opening does.
    func released(_ file: URL) {
        guard open == file.lastPathComponent else { return }
        letGoSaved.insert(file.lastPathComponent)
        opened(nil)
    }

    /// The piece's item once the batch is done with it (its notes written, or why not), waiting for the queue `seconds` at
    /// most (a long scan job's fetch, join and reading included); nil when it is not in the batch or still not done.
    func finished(_ file: URL, within seconds: Int = 600) async -> RecognitionItem? {
        for _ in 0..<(seconds * 4) {
            guard let item = status(of: file) else { return nil }
            if item.state == .done || item.state == .failed { return item }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        return nil
    }

    /// The piece now open on screen (nil when none); a piece left for it is read once another is open or none.
    func opened(_ url: URL?) {
        let now = url?.lastPathComponent
        guard now != open else { return }
        open = now
        if waiting {
            waiting = false
            Task { await run() }
        }
    }

    /// The next piece to read: the first queued that is not open on screen, else the open one when it is read by a scan
    /// job (`jobs`, or its job kept), whose notes wait until the screen lets it go (`letGo`, Andrei 2026-11-25: «Распознать
    /// ноты» on an open PDF goes on in the background), so the rest of a batch is not held behind it; with `jobsOnly`, only
    /// those with a scan job.
    static func next(in batch: RecognitionBatch, open: String?, jobsOnly: Bool = false, jobs: Bool = false) -> Int? {
        let queued = batch.items.indices.filter { batch.items[$0].state == .queued && (!jobsOnly || batch.items[$0].job != nil) }
        return queued.first { batch.items[$0].file != open } ?? queued.first { jobs || batch.items[$0].job != nil }
    }

    /// Waits while the piece `file` is open on screen with its notes read (`awaiting`: «Ноты готовы» on its PDF), until its
    /// screen lets it go (`released`) or closes; false once the batch no longer wants it (`wanted`).
    private func letGo(_ file: String, wanted: () -> Bool) async -> Bool {
        guard open == file else {
            letGoSaved.remove(file)
            return wanted()
        }
        awaiting = file
        defer { if awaiting == file { awaiting = nil } }
        while wanted(), open == file { try? await Task.sleep(nanoseconds: 500_000_000) }
        // Closed rather than let go: the screen's own save on leaving (in the background) lands before the file is read.
        if letGoSaved.remove(file) == nil { try? await Task.sleep(nanoseconds: 2_000_000_000) }
        return wanted()
    }

    /// What is happening to the piece's notes in the batch, if it is in it.
    func status(of url: URL) -> RecognitionItem? {
        batch?.items.first { $0.file == url.lastPathComponent }
    }

    private func run() async {
        guard !running, let account else { return }
        running = true
        defer {
            running = false
            waiting = batch.map { !$0.paused && $0.items.contains { $0.state == .queued } } ?? false
            revision += 1
        }
        while let current = batch, !current.paused, let index = Self.next(in: current, open: open, jobsOnly: jobsOnly, jobs: ScanServer.jobs) {
            guard let address = URL(string: current.address) else { return stop() }
            let item = current.items[index]
            if current.hosted, let player = account.player, DailyPages.used(player: player, defaults: defaults) + item.pages > DailyPages.limit {
                batch?.paused = true
                batch?.stopped = "limit"
                return RecognitionStore.save(batch, in: root)
            }
            batch?.items[index].state = .reading
            RecognitionStore.save(batch, in: root)
            let file = item.file
            let id = current.id
            let outcome = await Self.recognise(
                projects().appendingPathComponent(file), address: address, account: account, links: links, folders: root,
                // Heard only on the way without a job (a job's `hear` sets both), so no job's line stays.
                progress: { [weak self] in
                    self?.job = nil
                    self?.progress = (file, $0)
                },
                job: follow(item, index: index, batch: current.id),
                again: item.unread, read: item.read, session: session, words: words,
                isOpen: { self.open == file },
                letGo: { [weak self] in
                    await self?.letGo(file) { self?.batch?.id == id && self?.batch?.paused == false } ?? false
                }
            )
            if let timed = progress, timed.file == file { measured += timed.progress.milliseconds }
            progress = nil
            job = nil
            guard batch?.id == current.id, batch?.items.indices.contains(index) == true else { return }
            switch outcome {
            case .success(let read):
                batch?.items[index].state = .done
                batch?.items[index].job = nil
                batch?.items[index].unread = read.unread.isEmpty ? nil : read.unread
                batch?.items[index].read = read.read
                batch?.items[index].reason = read.why
                if current.hosted, let player = account.player { DailyPages.add(read.pages, player: player, defaults: defaults) }
            case .failure(let failure) where failure.open:
                // Read again once the screen closes or lets it go (`opened`), not at once: the loop would pick it again.
                batch?.items[index].state = .queued
                RecognitionStore.save(batch, in: root)
                return
            case .failure(let failure):
                // Pages read again that did not work leave the piece with its notes and the line with «Повторить» (v1.3 i-1b).
                let again = item.unread != nil
                batch?.items[index].state = failure.stop == nil ? (again ? .done : .failed) : .queued
                batch?.items[index].reason = failure.stop == nil ? failure.reason : nil
                // A job that did not work is no longer waited for; one the batch stopped at is asked again on «Продолжить».
                if failure.stop == nil, let sent = batch?.items[index].job {
                    batch?.items[index].job = nil
                    Task { await ScanServer.deleteJob(sent.id, to: ScanTarget(address: address, account: account)) }
                }
                if let stop = failure.stop {
                    batch?.paused = true
                    batch?.stopped = stop
                }
            }
            RecognitionStore.save(batch, in: root)
            revision += 1
        }
    }

    /// How the batch follows the item's scan job: one kept from before, else a new one with scan jobs on (version 1.3);
    /// nil to send the PDF to `/recognise` as before. A new job's id is kept in the batch at once, so a relaunch finds it.
    private func follow(_ item: RecognitionItem, index: Int, batch id: String) -> RecognitionJob? {
        guard item.job != nil || ScanServer.jobs else { return nil }
        let file = item.file
        let wanted = { [weak self] in self?.batch?.id == id && self?.batch?.paused == false }
        return RecognitionJob(
            kept: item.job,
            keep: { [weak self] made in
                guard let self, self.batch?.id == id, self.batch?.items.indices.contains(index) == true else { return }
                self.batch?.items[index].job = made
                RecognitionStore.save(self.batch, in: self.root)
            },
            hear: { [weak self] status in
                self?.job = (file, status)
                self?.progress = (file, status.progress)
            },
            wanted: wanted,
            ready: { [weak self] in
                // The screen saves the open piece over anything written meanwhile: its readings wait until it lets it go.
                await self?.letGo(file, wanted: wanted) ?? false
            }
        )
    }

    /// One piece's PDF read by the scan server and its notes put into the same piece (`document.read`), as «Распознать
    /// ноты» on its PDF does: the pages sent and those no engine read, or why not. `isOpen` says, just before the notes
    /// are written, whether the piece is open on screen now; `progress` hears as each page is sent and read; `job`, the scan
    /// job it is read by (version 1.3), deleted on the server once the notes are written, its requests going by `session`;
    /// `again`, the pages of a piece with notes no engine read, read again into its notes (v1.3 i-1b); `letGo`, once the
    /// notes are read while the piece is open, waits for its screen to let it go (false: not now); `words`, the reasons'.
    static func recognise(_ url: URL, address: URL, account: Account, links: URL, folders: URL, progress: ScanProgressListener? = nil, job: RecognitionJob? = nil, again unread: [Int]? = nil, read notes: [Int]? = nil, session: URLSession = .shared, words: (any RecognitionWords)? = nil, isOpen: () -> Bool, letGo: () async -> Bool = { false }) async -> Result<RecognitionRead, RecognitionFailure> {
        let language = AppLanguage.current
        guard let summary = await PieceSummary.read(url), let project = try? Data(contentsOf: url) else {
            return .failure(RecognitionFailure(reason: reason(ScanProblem.fileMissing, words)))
        }
        if summary.hasNotes {
            guard let unread, !unread.isEmpty else { return .success(RecognitionRead()) }
            guard let job, let notes else { return .failure(RecognitionFailure(reason: reason(ScanProblem.noneRead, words))) }
            let pages = max(1, summary.originals.first(where: \.isDocument)?.pages ?? summary.documentPages.count)
            return await readAgain(unread, read: notes, pages: pages, url: url, project: project, id: summary.id, to: ScanTarget(address: address, account: account, session: session), words: words, job: job, isOpen: isOpen)
        }
        var pdf: Data?
        if AwayPdf.isAway(summary) {
            switch await AwayPdf.read(url, summary, links: links, folders: folders) {
            case .success(let found): pdf = found.data
            case .failure(let away): return .failure(RecognitionFailure(reason: reason(away, words), stop: away == .offline ? "offline" : nil))
            }
        }
        guard case .success(let open) = await OpenPiece.open(fileName: url.lastPathComponent, data: project, language: language, pdf: pdf), open.isDocument else {
            return .failure(RecognitionFailure(reason: reason(ScanProblem.unreadablePdf, words)))
        }
        let piece = open.id
        let away = pdf
        // The file as it is once the notes are back: a piece open on screen while its job was read was saved there since.
        let current: () async -> Int32? = {
            guard let now = try? Data(contentsOf: url), now != project else { return piece }
            guard case .success(let again) = await OpenPiece.open(fileName: url.lastPathComponent, data: now, language: language, pdf: away) else { return nil }
            guard again.isDocument else {
                _ = await MusicCore.run { MusicCore.close(piece: again.id) }
                return nil
            }
            return again.id
        }
        let outcome = await read(piece, url: url, id: summary.id, to: ScanTarget(address: address, account: account, session: session), words: words, progress: progress, job: job, current: current, isOpen: isOpen, letGo: letGo)
        _ = await MusicCore.run { MusicCore.close(piece: piece) }
        return outcome
    }

    /// `current` gives the piece as its file is when the notes are back: `piece` itself, or the file opened again when it
    /// was saved meanwhile, closed here once the notes are written into it.
    private static func read(_ piece: Int32, url: URL, id: String?, to target: ScanTarget, words: (any RecognitionWords)?, progress: ScanProgressListener?, job: RecognitionJob?, current: () async -> Int32?, isOpen: () -> Bool, letGo: () async -> Bool) async -> Result<RecognitionRead, RecognitionFailure> {
        let document = await MusicCore.run { PieceCore(piece: piece).send(.document) }
        guard let object = facadeObject(document), let base64 = object["pdf"] as? String, let data = Data(base64Encoded: base64) else {
            return .failure(RecognitionFailure(reason: reason(ScanProblem.unreadablePdf, words)))
        }
        let name = (object["fileName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "score.pdf"
        let pages = max(1, PDFDocument(data: data)?.pageCount ?? 1)
        var sent: ScanJobRecord?
        let scanning: Result<ScanResult, ScanProblem>
        if let job, pages <= ScanParts.mostPages,
           let byJob = await ScanServer.readByJob(fileName: name, data: data, pages: pages, to: target, job: job.kept, keep: job.keep, hear: job.hear, wanted: job.wanted, ready: job.ready) {
            scanning = byJob.map { $0.result }
            if case .success(let read) = byJob { sent = read.job }
        } else {
            scanning = await ScanServer.recognise(fileName: name, data: data, address: target.address, account: target.account, progress: progress)
        }
        switch scanning {
        case .failure(.stopped):
            return .failure(RecognitionFailure(reason: "", open: true))
        case .failure(let problem):
            return .failure(RecognitionFailure(reason: reason(problem, words), stop: stop(problem)))
        case .success(let scanned):
            // Read without a job too (a PDF read on the iPad, an older server, a long PDF in parts): the notes wait for the
            // open piece's screen as a job's do, rather than being read again.
            if isOpen(), !(await letGo()) { return .failure(RecognitionFailure(reason: "", open: true)) }
            guard let into = await current() else { return .failure(RecognitionFailure(reason: reason(ScanProblem.unreadablePdf, words))) }
            // The pages' reports are kept with the notes, as the PDF's and the photos' own panels keep them (v1.5 i-7: photos
            // go by job now), so Check tells each page's quality; music-core's refusal of them leaves them out (DocumentRead.call).
            let request = DocumentRead.request(scanned, pages: pages, language: AppLanguage.current, now: Date())
            let answer = await DocumentRead.call(piece: into, request)
            if into != piece { _ = await MusicCore.run { MusicCore.close(piece: into) } }
            guard let read = facadeObject(answer), read["error"] == nil, let file = read["file"] as? String else {
                return .failure(RecognitionFailure(reason: facadeObject(answer)?["message"] as? String ?? reason(ScanProblem.noneRead, words)))
            }
            if isOpen() { return .failure(RecognitionFailure(reason: "", open: true)) }
            if let failed = await write(file, to: url, project: id, words: words) { return .failure(failed) }
            // Saved: the job goes from the server now, not after its 10 minutes' grace (lead's decision, version 1.3).
            if let sent { await ScanServer.deleteJob(sent.id, to: target) }
            return .success(RecognitionRead(pages: pages, unread: scanned.unread, read: scanned.read))
        }
    }

    /// The pages of a piece with notes no engine read, read again and put into its notes (`ScanPageAgain`, v1.3 i-1b), its
    /// PDF of `pages` pages having `read` in the notes: the file written unless the piece is open on screen now, then the job
    /// deleted; the pages sent, those still unread and why.
    private static func readAgain(_ unread: [Int], read notes: [Int], pages: Int, url: URL, project: Data, id: String?, to target: ScanTarget, words: (any RecognitionWords)?, job: RecognitionJob, isOpen: () -> Bool) async -> Result<RecognitionRead, RecognitionFailure> {
        let language = AppLanguage.current
        guard case .success(let open) = await OpenPiece.open(fileName: url.lastPathComponent, data: project, language: language, asPdf: true), open.isDocument else {
            return .failure(RecognitionFailure(reason: reason(ScanProblem.unreadablePdf, words)))
        }
        let piece = open.id
        let document = await MusicCore.run { PieceCore(piece: piece).send(.document) }
        _ = await MusicCore.run { MusicCore.close(piece: piece) }
        guard let base64 = facadeObject(document)?["pdf"] as? String, let data = Data(base64Encoded: base64) else {
            return .failure(RecognitionFailure(reason: reason(ScanProblem.unreadablePdf, words)))
        }
        switch await ScanPageAgain.read(unread, read: notes, pages: pages, file: url, pdf: data, to: target, job: job, language: language) {
        case .failure(.stopped):
            return .failure(RecognitionFailure(reason: "", open: true))
        case .failure(let problem):
            return .failure(RecognitionFailure(reason: reason(problem, words), stop: stop(problem)))
        case .success(let outcome):
            if isOpen() { return .failure(RecognitionFailure(reason: "", open: true)) }
            if let failed = await write(outcome.file, to: url, project: id, words: words) { return .failure(failed) }
            await ScanServer.deleteJob(outcome.job.id, to: target)
            return .success(RecognitionRead(pages: unread.count, unread: outcome.unread, read: outcome.read, why: outcome.why.map { reason($0, words) }))
        }
    }

    /// The piece's project file written with the notes read; why not, or nil. A piece deleted from the library while it was
    /// read is not written back (v1.5 r-2b: it came back with its notes), nor over another piece's file under its name (a new
    /// import of the same PDF): the file must still be the project `id` read at the start, when it had one. Else the batch
    /// says it is no longer in the library, and its job goes from the server as a job that did not work does.
    static func write(_ file: String, to url: URL, project id: String?, words: (any RecognitionWords)?) async -> RecognitionFailure? {
        // E-scan-8: a piece the player deleted is never made again behind their back, nor written over the piece that took
        // its file's name.
        let missing = RecognitionFailure(reason: reason(ScanProblem.fileMissing, words))
        guard FileManager.default.fileExists(atPath: url.path) else { return missing }
        if let id, await PieceSummary.read(url)?.id != id { return missing }
        do {
            try Data(file.utf8).write(to: url, options: .atomic)
            return nil
        } catch {
            return RecognitionFailure(reason: error.localizedDescription)
        }
    }

    /// A reason kept: the server's, music-core's or the system's words as they are, the app's own in `words` (none without).
    static func reason(_ problem: Error, _ words: (any RecognitionWords)?) -> String {
        if case .server(let said)? = problem as? ScanProblem { return said }
        return words?.reason(problem) ?? ""
    }

    /// The problems that stop the batch rather than fail one piece: every piece after would meet them too.
    private static func stop(_ problem: ScanProblem) -> String? {
        switch problem {
        case .signIn: "signIn"
        case .signInAgain: "signInAgain"
        case .signInUnavailable: "signInUnavailable"
        case .offline: "offline"
        case .needsPro: "needsPro"
        case .unreachable, .notAScanServer: "unreachable"
        case .tooLarge, .tooManyPages, .server, .engineMissing, .unreadableAnswer, .unreadablePdf, .noneRead, .notJoined, .noJobs, .marksNotRead, .fileMissing, .onPage, .slow, .stopped: nil
        }
    }
}
