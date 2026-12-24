import Foundation

/// PDF | Notes (0023; Andrei, 2026-11-04): the two views of a piece with notes and a PDF kept inside it (testing item 16,
/// since 2026-11-07), or, for notes read between 2026-11-05 and 2026-11-07, a PDF piece and the notes read from it, linked
/// by the notes' `readFrom`. The switch in the bar goes from one to the other, landing roughly on the same stretch of music
/// by where each of the PDF's pages starts in the notes, as the web app's `ViewSwitch` does (`PdfNotesSwitch`).
struct PageMap: Equatable, Sendable {
    /// Where each page starts in the notes, in ticks, from page 1.
    let starts: [Double]

    /// Where a page starts, the next with notes for one the notes have nothing of; a page past the last starts where the last
    /// does. The first with notes starts with them, though the pages before it have taken their first ticks.
    func start(of page: Int) -> Double {
        guard !starts.isEmpty else { return 0 }
        let page = withNotes(min(max(page, 1), starts.count))
        return starts[page - 1] == Double(page - 1) ? 0 : starts[page - 1]
    }

    /// The page a place in the notes is on, from 1: the last with notes that starts at or before it.
    func page(of tick: Double) -> Int {
        var page = 1
        while page < starts.count && starts[page] <= tick {
            page += 1
        }
        return withNotes(page)
    }

    /// The page itself, or the next with notes for one the notes have nothing of: music-core gives that a tick, right
    /// before the next (`PageMap.OfPdf`).
    private func withNotes(_ page: Int) -> Int {
        var page = page
        while page < starts.count && starts[page] - starts[page - 1] == 1 { page += 1 }
        return page
    }
}

/// The piece's other view: the project file to open and how the PDF's pages match the notes.
struct OtherView: Equatable, Sendable {
    let file: URL
    let pages: PageMap
    /// The other view's project id, by which this iPad keeps how its notes show (`PieceChoice`): the PDF's «Инструмент»
    /// and its shelf's «Тональность» keep a choice for the Notes they open (v1.10, v1.13); nil where it is not known.
    var project: String?

    /// The other view of the project at `file`: for a piece with notes and a PDF, the same file in its other view; for notes
    /// read from a PDF piece, that PDF piece; for a PDF piece, the notes read from it most recently opened. Nil when there is
    /// none on the device. `own` is what music-core said of the piece as it opened it (`OpenPiece.own`): a file that holds
    /// both views is known from it, whatever the library's summaries hold for that path (#495 BUG-02: the PDF view showed
    /// only «PDF» where the library had no line for the file under that URL); the summaries find the other piece of a pair.
    static func of(_ file: URL, own: PieceSummary? = nil, in summaries: [URL: PieceSummary]) -> OtherView? {
        if let own, own.hasNotes && own.document {
            return OtherView(file: file, pages: PageMap(starts: own.documentPages), project: own.id)
        }
        guard let summary = summaries[file] ?? own else { return nil }
        if summary.hasNotes && summary.document {
            return OtherView(file: file, pages: PageMap(starts: summary.documentPages), project: summary.id)
        }
        if let pdf = summary.readFrom {
            guard let found = summaries.first(where: { $0.value.id == pdf && !$0.value.hasNotes }) else { return nil }
            return OtherView(file: found.key, pages: PageMap(starts: summary.readFromPages), project: found.value.id)
        }
        guard !summary.hasNotes, let id = summary.id else { return nil }
        let notes = summaries
            .filter { $0.value.readFrom == id && $0.value.hasNotes }
            .max { $0.value.lastOpened < $1.value.lastOpened }
        return notes.map { OtherView(file: $0.key, pages: PageMap(starts: $0.value.readFromPages), project: $0.value.id) }
    }
}

/// Where the other view opens: a PDF at a page, from 1, or the notes at a place in ticks; or as the player left that view,
/// when it was kept on the device (ViewStates, #511 section 10).
enum Landing: Equatable, Sendable {
    case page(Int)
    case tick(Double)
    case kept

    var page: Int? {
        if case .page(let page) = self { return page }
        return nil
    }

    var tick: Double? {
        if case .tick(let tick) = self { return tick }
        return nil
    }

    /// Whether the notes stay out of sight until they stand at their place (#533 6): a place in the music or the view kept
    /// are reached only once the pages are drawn, and the top of the first page is not to show on the way.
    static func holdsTheNotes(_ landing: Landing?) -> Bool {
        landing?.tick != nil || landing == .kept
    }

    /// Whether the score shows its pages as soon as they are drawn and at the place in the music: all but the view kept,
    /// which shows once the "Notes" view is back (`returnToNotesView`).
    static func notesShowOnRender(_ landing: Landing?) -> Bool {
        landing != .kept
    }
}
