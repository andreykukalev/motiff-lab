import Foundation
import PDFKit

/// «PDF | Ноты» keeps the line in view at its height on the screen (#1352; `behavior.ru.md` part 4: «оставляет ту же строку на
/// том же месте экрана»): where the lines are printed is read from the PDF's own pages (`PdfStaves`), which bars they have
/// is music-core's (`LinesAnswer.paper`), so the notes may stand on any lines. A view nobody moved comes back as it was.
@MainActor
final class PolkaPdfSameLine {
    private let score: ScoreController
    private let notes: ScoreLines
    private let pdf: PdfController
    private let piece: PieceCore
    private let pages: PageMap
    private var printed: PdfPrintedLines?
    private var source: (document: PDFDocument, pictures: PdfPictures)?
    /// Where the lines of the pages read so far lie, by page.
    private var found: [Int: [PdfAhead.Span]] = [:]
    /// The pages, and the notes with the place chosen in them, as they were when the notes came back from the PDF.
    private var parted: (pdf: PdfViewState, notes: ScoreLineStand, place: Double?)?
    private var reading: Task<Void, Never>?

    init(_ score: ScoreController, _ pdf: PdfController, piece: Int32, pages: PageMap) {
        self.score = score
        notes = ScoreLines(score)
        self.pdf = pdf
        self.piece = PieceCore(piece: piece)
        self.pages = pages
    }

    /// Where the PDF opens from the notes: as it was left when neither they nor the chosen `place` in view moved since,
    /// else at the line that sounds, has the place or is in the middle of the view. Nil where the lines are not known, or
    /// the notes show two pages side by side, whole both: the page is known then, and no line of them is the one in view.
    func start(sound: Double?, place: Double?) async -> PdfStart? {
        guard let seen = await notes.inView(holding: sound ?? place) else { return nil }
        if sound == nil, let parted, parted.place == place, parted.notes.tick == seen.tick, abs(parted.notes.y - seen.y) < 1 { return .left(parted.pdf) }
        guard !(score.turnsPages && score.pages.last > score.pages.first), let line = await lines()?.line(holding: seen.tick),
              let spans = await spans(on: line.page), spans.indices.contains(line.number) else { return nil }
        let span = spans[line.number]
        return .line(PdfLineStand(page: line.page, middle: (span.top + span.bottom) / 2, y: seen.y))
    }

    /// Brings the notes to the line in the middle of the PDF's view; false where it is not known.
    func bringNotes() async -> Bool {
        var parts: [Int: [PdfAhead.Span]] = [:]
        for page in pdf.pagesToRead { parts[page] = await spans(on: page) }
        guard let line = pdf.lineInMiddle(of: parts), let tick = printed?.middle(of: .init(page: line.stand.page, number: line.number)) else { return false }
        return await notes.stand(on: ScoreLineStand(tick: tick, y: line.stand.y))
    }

    /// The notes come back from the PDF, with the `place` chosen in them in view or nil: how both stand is kept, the notes'
    /// a moment later, as the web view tells its scroll only with its next frame.
    func part(place: Double?) {
        parted = nil
        guard let left = pdf.place else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard let self, let seen = await notes.inView(holding: place) else { return }
            parted = (left, seen, place)
        }
    }

    /// Reads where the lines of `page` lie before they are asked for, in place of the page asked for before; starts a task.
    func readAhead(_ page: Int) {
        reading?.cancel()
        guard page > 0, found[page] == nil else { return }
        reading = Task(priority: .utility) { [weak self] in _ = await self?.spans(on: page) }
    }

    private func spans(on page: Int) async -> [PdfAhead.Span]? {
        guard let document = pdf.document else { return nil }
        if source?.document !== document {
            source = PdfPictures(document).map { (document, $0) }
            found = [:]
        }
        if let kept = found[page] { return kept }
        guard let count = await lines()?.count(on: page), count > 0, let spans = await source?.pictures.lines(ofPage: page, count: count) else { return nil }
        if pdf.document === document { found[page] = spans }
        return spans
    }

    /// The lines of the PDF, asked of music-core until they are known: an earlier piece's are read when they are chosen.
    private func lines() async -> PdfPrintedLines? {
        if let printed { return printed }
        guard let starts = await piece.lines().value?.paper, !starts.isEmpty else { return nil }
        printed = PdfPrintedLines(starts: starts, pages: pages)
        return printed
    }
}
