import Combine
import Foundation

/// The PDFs whose notes are being read, by their files, kept by the library while their pieces are left, and until the
/// notes that came are shown: such a piece opens on its PDF, which tells that they are ready (canvas PD-17). Asked for in
/// the piece or in its row of the library (L2-09), they are read one at a time (PdfNotesQueue). Changes as any of its
/// readings does, for the rows to say so.
@MainActor
final class PdfNotesReadings: ObservableObject {
    private var readings: [URL: (reading: PdfNotesReading, changes: AnyCancellable)] = [:]
    private let library: LibraryModel
    private let checks: PdfChecks
    private let queue = PdfNotesQueue()

    init(library: LibraryModel, checks: PdfChecks) {
        (self.library, self.checks) = (library, checks)
    }

    /// The reading of the PDF of `piece`, the same while the app runs; nil where the notes could not be kept.
    func reading(of piece: OpenPiece) -> PdfNotesReading? {
        guard let file = piece.file, !piece.readOnly else { return nil }
        return reading(file, project: piece.own?.id)
    }

    /// That of a piece deleted, whose file's name this one has now, is over.
    private func reading(_ file: URL, project: String?) -> PdfNotesReading {
        if let reading = kept(file, project: project) { return reading }
        let key = file.standardizedFileURL
        readings[key]?.reading.stop()
        let reading = PdfNotesReading(file: file, project: project, checks: checks, queue: queue) { [library] in await library.reload() }
        readings[key] = (reading, reading.objectWillChange.sink { [weak self] in self?.objectWillChange.send() })
        return reading
    }

    // MARK: - The library's rows

    /// The reading of a piece in the library; nil while none was asked for.
    func reading(of entry: LibraryEntry) -> PdfNotesReading? {
        kept(entry.url, project: entry.project)
    }

    /// Whether the notes of `entry` could be kept in its file: not in one a newer build saved.
    func mayKeep(_ entry: LibraryEntry) -> Bool {
        library.summaries[entry.url]?.readOnly == false
    }

    /// «Прочитать ноты» in the row, after those asked for before.
    func start(_ entry: LibraryEntry) {
        guard mayKeep(entry) else { return }
        reading(entry.url, project: entry.project).start(ahead: false)
    }

    // MARK: - The piece on the screen

    /// How the piece on the screen came by its notes, for its screen to begin on its PDF; nil for one that did not just now.
    func landing(of piece: OpenPiece) -> PolkaPieceLanding? {
        guard !piece.isDocument, let reading = kept(for: piece), [.placing, .ready].contains(reading.step) else { return nil }
        return .notesOfPdf(shown: reading.showsNotes, followed: reading.followed)
    }

    /// `piece` opened again in its place, with its notes: on its PDF, or `onNotes`; not once it is left. What was just written on the
    /// PDF is in its file first, which is what opens.
    func show(_ piece: OpenPiece, onNotes: Bool) {
        kept(for: piece)?.showsNotes = onNotes
        let library = library
        Task {
            await PieceFileKeeper.shared.settled(piece.id)
            await library.reopen(piece)
        }
    }

    /// The notes of `piece` are on its screen, or told of: it opens as any other from here on. A piece that is still only a PDF
    /// landed on something else.
    func landed(_ piece: OpenPiece) {
        guard !piece.isDocument, kept(for: piece) != nil, let file = piece.file else { return }
        readings[file.standardizedFileURL] = nil
    }

    private func kept(for piece: OpenPiece) -> PdfNotesReading? {
        piece.file.flatMap { kept($0, project: piece.own?.id) }
    }

    private func kept(_ file: URL, project: String?) -> PdfNotesReading? {
        readings[file.standardizedFileURL].flatMap { $0.reading.project == project ? $0.reading : nil }
    }
}
