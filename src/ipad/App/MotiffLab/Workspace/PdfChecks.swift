import Combine
import Foundation

/// The file the checks of PDFs are kept in on this iPad, by the PDFs' content, never in a piece: one JSON file in
/// Application Support. One that cannot be read is no loss: the PDFs are checked again.
struct PdfCheckFile: Sendable {
    let url: URL

    static var standard: PdfCheckFile {
        PdfCheckFile(url: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("PdfChecks.json"))
    }

    func read() -> [String: KeptPdfCheck] {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode([String: KeptPdfCheck].self, from: $0) } ?? [:]
    }

    func write(_ kept: [String: KeptPdfCheck]) async {
        await Task.detached(priority: .utility) {
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            if let data = try? JSONEncoder().encode(kept) { try? data.write(to: url, options: .atomic) }
        }.value
    }
}

/// The PDFs without notes in the library checked in the background, on the iPad and with no network, for what it would read
/// of their notes (#1428; canvas L2-11): each file once, kept by its content; again once the reader has learned something,
/// if it was not read whole. One at a time: the pieces just added, then those whose rows are in view, then the rest. A PDF
/// is read page by page, so music-core is free for whatever else is asked between two pages, and the check rests while
/// `isResting` says so. A PDF that is only in the cloud is not downloaded for it.
@MainActor
final class PdfChecks: ObservableObject {
    @Published private(set) var marks: PdfMarks
    /// A piece is on the screen or being opened, or the library is not read yet. At first it rests.
    var isResting = true {
        didSet {
            guard !isResting, oldValue else { return }
            // A PDF that could not be reached may be here by now.
            tried = []
            goOn()
        }
    }

    private let library: LibraryModel
    private let file: PdfCheckFile
    /// Where the links to PDFs in the player's folders are kept.
    private let links: URL
    private let folders: URL
    /// The reader's name with its version; nil until music-core said it.
    private var engine: String?
    /// The library's pieces when it was read last; nil until it was. The pieces that came to it since are `added`.
    private var known: Set<URL>?
    private var added: [URL] = []
    /// The pieces whose rows are in view, in the order they came into it: twice while a new row of a piece stands and its old
    /// one has not gone yet.
    private var inView: [URL] = []
    /// The pieces whose PDF could not be reached, since the check rested last.
    private var tried: Set<URL> = []
    private var running: Task<Void, Never>?
    private var watching: AnyCancellable?

    init(library: LibraryModel, file: PdfCheckFile = .standard, links: URL = OriginalLinks.folder, folders: URL = ImportFolders.root) {
        (self.library, self.file, self.links, self.folders) = (library, file, links, folders)
        marks = PdfMarks(kept: file.read())
        watching = library.$entries.sink { [weak self] in self?.listed($0) }
    }

    /// The row of a piece without notes came into view, or went out of it.
    func row(of piece: URL, inView now: Bool) {
        if now {
            inView.append(piece)
        } else if let gone = inView.firstIndex(of: piece) {
            inView.remove(at: gone)
        }
    }

    /// What is known of the PDF of `piece`; nil when it is to be read first: it never was, or a reader that has learned
    /// something since is to read it again.
    func result(of piece: URL) -> PdfCheck? {
        guard let content = entry(piece)?.pdf?.content, !isNew(content) else { return nil }
        return marks.kept[content]?.check
    }

    /// The same, found now by reading the PDF of the `open` piece, though the checks rest, and kept; nil when music-core
    /// does not answer, or the task was cancelled.
    func check(_ piece: URL, of project: String?, open: Int32) async -> PdfCheck? {
        await learnReader()
        if let known = result(of: piece) { return known }
        let reader = PdfReader(withMusic: false)
        defer { reader.close() }
        guard await reader.open(open), let check = await read(reader, while: { !Task.isCancelled }) else { return nil }
        await keep(check, of: piece, project: project)
        return check
    }

    /// What the PDF of `piece` turned out to be, by a reading of its notes: it is said from here on. Not of another piece,
    /// which has the file's name since `project` was deleted.
    func keep(_ check: PdfCheck, of piece: URL, project: String?) async {
        await learnReader()
        guard let entry = entry(piece), entry.project == project, let content = entry.pdf?.content else { return }
        await keep(check, content)
    }

    private func keep(_ check: PdfCheck, _ content: String) async {
        let kept = KeptPdfCheck(engine: engine ?? "", check: check)
        guard marks.kept[content] != kept else { return }
        marks.kept[content] = kept
        await file.write(marks.kept)
    }

    private func entry(_ piece: URL) -> LibraryEntry? {
        library.entries.first { $0.url.standardizedFileURL == piece.standardizedFileURL }
    }

    private func learnReader() async {
        if engine == nil { engine = await MusicCore.run { facadeObject(MusicCore.version())?["reader"] as? String } ?? "" }
    }

    /// Every page read for what can be, while `goesOn`; nil when music-core did not answer, or it was not to go on.
    private func read(_ reader: PdfReader, while goesOn: () -> Bool) async -> PdfCheck? {
        while reader.pages.next != nil {
            guard goesOn(), await reader.readNext() else { return nil }
        }
        return reader.pages.check
    }

    /// The PDF of a piece was looked for as the piece was opened and is not on this iPad.
    func isNotHere(_ piece: URL) {
        marks.away.insert(piece)
    }

    private func listed(_ entries: [LibraryEntry]) {
        guard known != nil || !entries.isEmpty else { return }
        let files = Set(entries.map(\.url))
        if let known { added += entries.map(\.url).filter { !known.contains($0) } }
        added.removeAll { !files.contains($0) }
        known = files
        goOn()
    }

    /// Starts the checks where there is one to do and none goes on.
    private func goOn() {
        guard !isResting, running == nil else { return }
        // Held for one PDF at a time: the checks of a library that went (the app in another language) end with it.
        running = Task { [weak self] in while await self?.checkNext() == true {} }
    }

    /// Checks the PDF whose turn it is; false when none is due or the checks rest, and then none goes on.
    private func checkNext() async -> Bool {
        await learnReader()
        guard !isResting, let entry = next() else {
            running = nil
            return false
        }
        await check(entry)
        return true
    }

    private func next() -> LibraryEntry? {
        let due = library.entries.filter(isDue)
        let waiting = Dictionary(due.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        return (added + inView).lazy.compactMap { waiting[$0] }.first ?? due.first
    }

    private func isDue(_ entry: LibraryEntry) -> Bool {
        guard let pdf = entry.pdf, let content = pdf.content, !pdf.isAway, !tried.contains(entry.url),
              !marks.unanswered.contains(content) else { return false }
        return marks.away.contains(entry.url) || isNew(content)
    }

    /// Whether a PDF of this content is to be read: never checked, or by a reader that knew less and did not read it whole.
    private func isNew(_ content: String) -> Bool {
        guard let kept = marks.kept[content] else { return true }
        return kept.check.kind != .whole && kept.engine != engine
    }

    /// Checks the PDF of one piece; left where it is when the check is to rest meanwhile.
    private func check(_ entry: LibraryEntry) async {
        guard let content = entry.pdf?.content else { return }
        let found: (name: String, data: Data)
        switch await pdf(of: entry) {
        case .success(let read): found = read
        case .failure(let reason):
            tried.insert(entry.url)
            if reason.isAway, !marks.away.contains(entry.url) { marks.away.insert(entry.url) }
            return
        }
        if marks.away.contains(entry.url) { marks.away.remove(entry.url) }
        guard isNew(content) else { return }
        let reader = PdfReader(withMusic: false)
        defer { reader.close() }
        if await reader.open(fileName: found.name, data: found.data), let check = await read(reader, while: { !isResting }) {
            await keep(check, content)
        } else if !isResting {
            marks.unanswered.insert(content)
        }
    }

    /// The PDF of a piece, in its project file or read where this iPad links it, if it is on the iPad.
    private func pdf(of entry: LibraryEntry) async -> Result<(name: String, data: Data), AwayReason> {
        guard let summary = library.summaries[entry.url] else { return .failure(.unreadable) }
        return await AwayPdf.document(entry.url, summary, links: links, folders: folders, reading: LinkedFile.readHere)
    }
}
