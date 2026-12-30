import Foundation

/// The notes of one PDF piece got on the iPad (canvas PD-15 to PD-17, PD-19, PD-21, PD-22, L2-09): what the check of the PDF
/// says of them, then read page by page when the musician asks and the turn has come (PdfNotesQueue), on while they play or
/// leave the piece, and put into the piece's own file. The piece's screen shows how far it is and shows the notes
/// (PolkaPdfNotes), the library its row (PolkaLibraryReading); what reads is PdfReader. Not kept over a relaunch.
@MainActor
final class PdfNotesReading: ObservableObject, PdfNotesTurn {
    enum Step: Equatable {
        /// Nothing is asked: not yet, or it was stopped.
        case none
        /// «Распознать ноты» is open, and the PDF is being checked first.
        case looking
        /// The iPad reads the notes of the pages the check names.
        case offered(PdfCheck)
        /// It reads none: the check says why.
        case refused(PdfCheck)
        /// Asked for, and another PDF is being read.
        case queued
        case reading
        /// Every page was read and the notes are being put into the piece's file: there is nothing left to stop.
        case placing
        /// The notes are in the piece's file.
        case ready
        case failed
    }

    @Published private(set) var step = Step.none
    /// The page being read, from 1, of `count`.
    @Published private(set) var page = 1
    @Published private(set) var count = 1
    /// The notes show at once as the piece opens with them, asked for in the top bar, rather than its PDF.
    var showsNotes = false

    /// The piece's project file.
    let file: URL
    /// The piece itself: another may come to the file once this one is deleted.
    let project: String?
    private let checks: PdfChecks
    /// The library's, which owns it.
    private weak var queue: PdfNotesQueue?
    /// Told as the notes are in the file, before `step` is.
    private let finished: () async -> Void
    /// The piece while its screen shows it and until the screen's last save: the notes go into it, and its save has them.
    private var screen: Int32?
    /// The check being made for «Распознать ноты».
    private var looking: Task<Void, Never>?
    /// What reads now; another, or nil, ends the reading before.
    private var reader: PdfReader?
    private var notes: [String: Any]?
    /// What became of the work done in the notes the musician removed before these, in words; nil where there was nothing to tell.
    private(set) var followed: String?

    init(file: URL, project: String?, checks: PdfChecks, queue: PdfNotesQueue, finished: @escaping () async -> Void) {
        (self.file, self.project, self.checks, self.queue, self.finished) = (file, project, checks, queue, finished)
    }

    /// Whether the notes may still be asked for: they are neither on their way nor there.
    var mayAsk: Bool { ![.queued, .reading, .placing, .ready].contains(step) }

    // MARK: - The piece's screen

    /// The piece came on the screen as its PDF alone. Its file read just before the notes went into it: they go into the
    /// piece too.
    func opened(_ piece: Int32) {
        screen = piece
        guard let notes else { return }
        Task { _ = await give(notes, to: piece) }
    }

    /// The piece's screen went and its last save has ended. What was not begun is over.
    func left(_ piece: Int32) {
        guard screen == piece else { return }
        screen = nil
        if mayAsk { stop() }
    }

    // MARK: - The steps

    /// «Распознать ноты» opened: the answer is the check's, at once where the PDF was checked, else once it is.
    func look() {
        guard step == .none || step == .failed, let screen else { return }
        if let check = checks.result(of: file) { return answer(check) }
        step = .looking
        looking = Task {
            let check = await checks.check(file, of: project, open: screen)
            guard !Task.isCancelled else { return }
            // No answer says nothing of the PDF.
            if let check { answer(check) } else { step = .failed }
        }
    }

    private func answer(_ check: PdfCheck) {
        step = check.isReadable ? .offered(check) : .refused(check)
    }

    /// «Прочитать ноты»: the notes are read once the turn has come, `ahead` of the others that wait.
    func start(ahead: Bool) {
        guard mayAsk else { return }
        if case .refused = step { return }
        looking?.cancel()
        // Until the first page is read, as many as the check found with music.
        (step, page, count) = (.queued, 1, checks.result(of: file)?.lastPage ?? 1)
        queue?.add(self, ahead: ahead)
    }

    /// The turn has come: the pages are read and the notes put into the piece's file.
    func read() async {
        guard step == .queued else { return }
        let reader = PdfReader()
        (self.reader, step) = (reader, .reading)
        let opened = await open(reader)
        guard self.reader === reader else { return reader.close() }
        guard opened else { return end(.failed) }
        while let next = reader.pages.next {
            page = next
            let answered = await reader.readNext()
            guard self.reader === reader else { return }
            guard answered else { return end(.failed) }
            count = reader.pages.count
        }
        await place(reader)
    }

    /// What `reader` has read, put into the piece's file; the check says from here on what came of the PDF.
    private func place(_ reader: PdfReader) async {
        guard let check = reader.pages.check else { return end(.failed) }
        var joined: [String: Any]?
        if check.isReadable { joined = await reader.notes() }
        guard self.reader === reader else { return }
        guard let notes = joined else {
            let unread = check.isReadable ? check.unjoined : check
            end(.refused(unread))
            return await checks.keep(unread, of: file, project: project)
        }
        step = .placing
        await checks.keep(check, of: file, project: project)
        guard await put(notes) else { return end(.failed) }
        self.notes = notes
        await finished()
        end(.ready)
    }

    /// «Остановить», «Отменить», until the last page is read: no notes come, and the PDF is as it was.
    func stop() {
        guard step != .placing else { return }
        looking?.cancel()
        queue?.remove(self)
        end(.none)
    }

    /// A failure was told.
    func told() {
        if step == .failed { step = .none }
    }

    private func end(_ step: Step) {
        reader?.close()
        (reader, self.step) = (nil, step)
    }

    /// The PDF opened to be read: that of the piece on the screen, else the one its file leads to; again where the screen
    /// came or went meanwhile.
    private func open(_ reader: PdfReader) async -> Bool {
        while true {
            let piece = screen
            let done: Bool
            if let piece { done = await reader.open(piece) } else { done = await openFile(reader) }
            if done || screen == piece { return done }
        }
    }

    private func openFile(_ reader: PdfReader) async -> Bool {
        guard let summary = await PieceSummary.read(file), summary.id == project, !summary.hasNotes else { return false }
        switch await AwayPdf.document(file, summary) {
        case .success(let pdf): return await reader.open(fileName: pdf.name, data: pdf.data)
        case .failure(let reason):
            if reason.isAway { checks.isNotHere(file) }
            return false
        }
    }

    // MARK: - The notes into the piece's file

    /// The notes put into the piece on the screen, which writes them, else into its file; again where the screen came or went
    /// meanwhile, whose own save or read may have passed them by.
    private func put(_ notes: [String: Any]) async -> Bool {
        while true {
            let piece = screen
            let done: Bool
            if let piece { done = await give(notes, to: piece) } else { done = await giveToFile(notes) }
            if screen == piece { return done }
        }
    }

    /// The notes put into the open `piece` and its file written; notes it has already are these.
    private func give(_ notes: [String: Any], to piece: Int32) async -> Bool {
        let answer = facadeObject(await DocumentRead.call(piece: piece, notes))
        if let answer, let told = PolkaNotesFollowed.words(answer, .current) { followed = told }
        guard answer?["project"] != nil || answer?["error"] as? String == "unavailable", FileManager.default.fileExists(atPath: file.path) else { return false }
        return (try? await ProjectFiles.save(piece: piece, to: file)) != nil
    }

    /// The same for the piece in its file, opened for it: its PDF is read where it lies when it is not in the file.
    private func giveToFile(_ notes: [String: Any]) async -> Bool {
        guard let summary = await PieceSummary.read(file), summary.id == project, let data = try? Data(contentsOf: file) else { return false }
        if summary.hasNotes { return true }
        var pdf: Data?
        if AwayPdf.isAway(summary) {
            guard case .success(let found) = await AwayPdf.read(file, summary) else { return false }
            pdf = found.data
        }
        guard case .success(let piece) = await OpenPiece.open(fileName: file.lastPathComponent, data: data, language: AppLanguage.current, pdf: pdf) else { return false }
        let done = await give(notes, to: piece.id)
        _ = await MusicCore.run { MusicCore.close(piece: piece.id) }
        return done
    }
}

extension PdfNotesReading: PolkaNotesReading {
    var stage: PolkaNotesStage {
        switch step {
        case .none, .looking, .offered, .failed: .none
        case .refused: .refused
        case .queued: .queued
        case .reading: .reading(page: page, count: count, stoppable: true)
        case .placing: .reading(page: page, count: count, stoppable: false)
        case .ready: .ready
        }
    }
}
