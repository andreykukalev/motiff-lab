import Foundation

/// The notes of one PDF piece got on the iPad (canvas PD-15 to PD-17, PD-19): looked whether they can be read, read page by
/// page when the musician asks, on while they play or leave the piece, and put into the piece's own file. The piece's
/// screen shows how far it is and shows the notes (PolkaPdfNotes); what reads is PdfReader. Not kept over a relaunch.
@MainActor
final class PdfNotesReading: ObservableObject {
    enum Step: Equatable {
        /// Nothing is asked: not yet, or it was stopped.
        case none
        /// «Распознать ноты» is open: the first pages are read, to one whose notes can be.
        case looking
        case offered
        /// Of no page can they be: all are pictures (`scan`), or drawn in a way the reader does not know.
        case refused(scan: Bool)
        case reading
        /// Every page was read and the notes are being put into the piece's file: there is nothing left to stop.
        case placing
        /// The notes are in the piece's file.
        case ready
        case failed
    }

    @Published private(set) var step = Step.none
    /// The page being read, from 1, of `count`; `count` 0 until the first is.
    @Published private(set) var page = 1
    @Published private(set) var count = 0
    /// The notes show at once as the piece opens with them, asked for in the top bar, rather than its PDF.
    var showsNotes = false

    /// The piece's project file.
    let file: URL
    /// The piece itself: another may come to the file once this one is deleted.
    let project: String?
    /// Told as the notes are in the file, before `step` is.
    private let finished: () async -> Void
    /// The piece while its screen shows it and until the screen's last save: the notes go into it, and its save has them.
    private var screen: Int32?
    /// What reads now; another, or nil, ends the reading before.
    private var reader: PdfReader?
    private var notes: [String: Any]?

    init(file: URL, project: String?, finished: @escaping () async -> Void) {
        (self.file, self.project, self.finished) = (file, project, finished)
    }

    /// Whether «Распознать ноты» has something to offer.
    var mayAsk: Bool { ![.reading, .placing, .ready].contains(step) }

    // MARK: - The piece's screen

    /// The piece came on the screen as its PDF alone. Its file read just before the notes went into it: they go into the
    /// piece too.
    func opened(_ piece: Int32) {
        screen = piece
        guard step == .ready, let notes else { return }
        Task { _ = await give(notes, to: piece) }
    }

    /// The piece's screen went and its last save has ended. What was not begun is over.
    func left(_ piece: Int32) {
        guard screen == piece else { return }
        screen = nil
        if mayAsk { stop() }
    }

    // MARK: - The steps

    /// «Распознать ноты» opened: whether the notes can be read is found by reading, from the first page to one that is read.
    func look() {
        guard step == .none || step == .failed, let screen else { return }
        let reader = begin(.looking)
        Task {
            let open = await reader.open(screen)
            while open, self.reader === reader, reader.pages.read.isEmpty, reader.pages.next != nil {
                guard await read(reader) else { break }
            }
            guard self.reader === reader else { return reader.close() }
            if !reader.pages.read.isEmpty { return step = .offered }
            // Pages left unasked: music-core did not answer, which says nothing of the PDF.
            end(reader.pages.next == nil ? .refused(scan: reader.pages.check?.kind == .scan) : .failed)
        }
    }

    /// «Прочитать ноты»: the other pages are read and the notes put into the piece's file, with the iPad's time for it when
    /// the app is left.
    func start() {
        guard step == .offered, let reader else { return }
        step = .reading
        BackgroundTime.run { [self] in
            while reader.pages.next != nil {
                guard await read(reader) else {
                    if self.reader === reader { end(.failed) }
                    return
                }
            }
            let notes = await reader.notes()
            guard self.reader === reader else { return }
            step = .placing
            guard let notes, await put(notes) else { return end(.failed) }
            self.notes = notes
            await finished()
            end(.ready)
        }
    }

    /// «Остановить», until the last page is read: no notes come, and the PDF is as it was.
    func stop() {
        guard step != .placing else { return }
        end(.none)
    }

    /// A failure was told.
    func told() {
        if step == .failed { step = .none }
    }

    private func begin(_ step: Step) -> PdfReader {
        let reader = PdfReader()
        (self.reader, self.step, page) = (reader, step, 1)
        return reader
    }

    private func end(_ step: Step) {
        reader?.close()
        (reader, self.step) = (nil, step)
    }

    /// The next page read; false when it is not, or the reading is over.
    private func read(_ reader: PdfReader) async -> Bool {
        page = reader.pages.next ?? page
        guard await reader.readNext(), self.reader === reader else { return false }
        count = reader.pages.count
        return true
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
        case .reading: .reading(page: page, count: count, stoppable: true)
        case .placing: .reading(page: page, count: count, stoppable: false)
        case .ready: .ready
        }
    }
}

/// The PDFs whose notes are being read, by their files, kept by the library while their pieces are left, and until the
/// notes that came are shown: such a piece opens on its PDF, which tells that they are ready (canvas PD-17).
@MainActor
final class PdfNotesReadings: ObservableObject {
    private var readings: [URL: PdfNotesReading] = [:]
    private let library: LibraryModel

    init(library: LibraryModel) {
        self.library = library
    }

    /// The reading of the PDF of `piece`, the same while the app runs; nil where the notes could not be kept. That of a piece
    /// deleted, whose file's name this one has now, is over.
    func reading(of piece: OpenPiece) -> PdfNotesReading? {
        guard let file = piece.file, piece.own?.readOnly != true else { return nil }
        if let reading = kept(for: piece) { return reading }
        let key = file.standardizedFileURL
        readings[key]?.stop()
        let reading = PdfNotesReading(file: file, project: piece.own?.id) { [library] in await library.reload() }
        readings[key] = reading
        return reading
    }

    /// How the piece on the screen came by its notes, for its screen to begin on its PDF; nil for one that did not just now.
    func landing(of piece: OpenPiece) -> PolkaPieceLanding? {
        guard !piece.isDocument, let reading = kept(for: piece), [.placing, .ready].contains(reading.step) else { return nil }
        return .notesOfPdf(shown: reading.showsNotes)
    }

    /// `piece` opened again in its place, with its notes: on its PDF, or `onNotes`; not once it is left.
    func show(_ piece: OpenPiece, onNotes: Bool) {
        kept(for: piece)?.showsNotes = onNotes
        let library = library
        Task { await library.reopen(piece) }
    }

    /// The notes of `piece` are on its screen, or told of: it opens as any other from here on. A piece that is still only a PDF
    /// landed on something else.
    func landed(_ piece: OpenPiece) {
        guard !piece.isDocument, kept(for: piece) != nil, let file = piece.file else { return }
        readings[file.standardizedFileURL] = nil
    }

    private func kept(for piece: OpenPiece) -> PdfNotesReading? {
        piece.file.flatMap { readings[$0.standardizedFileURL] }.flatMap { $0.project == piece.own?.id ? $0 : nil }
    }
}
