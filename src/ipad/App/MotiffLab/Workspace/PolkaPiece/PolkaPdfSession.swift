import Combine
import os
import SwiftUI

/// A PDF's pages open on a screen, of a piece that is only a PDF (PolkaPdfScreen; kit rules, «Полка „Место в центре“, PDF и
/// скрытие панелей») or over the notes of one that has both (PolkaPiecePdfScreen, PolkaPdfBeside): the pages (`pdf`, which
/// keeps the page on this iPad), whether the panels are away and the notice, the notes' own beside them, and, with no
/// notes, the metronome at the piece's own tempo. It holds them and wires them; what each knows is its own.
@MainActor
final class PolkaPdfSession: ObservableObject {
    let piece: OpenPiece
    let text = UIText.current
    let pdf = PdfController()
    let panels: PolkaPanelsAway
    let told: PolkaTold
    /// The notes these pages stand over; nil for a piece that is only a PDF.
    let notes: PolkaPieceSession?
    /// What of the pages shows, for their map, and the pages led by it.
    let sheet: PolkaPdfSheetLead
    /// The stylus on the pages, and a finger with it through the pencil's capsule.
    let stylus: PdfStylus
    /// The musician's takes over a piece that is only a PDF; over notes they are the notes' (PolkaPieceTools).
    let takes: PolkaTakes?
    /// All the pages at once, in place of those in view.
    let contents = PolkaPdfContents()
    /// «Открыть ноты» of a notice: the notes at the page the pages were turned to, as the switch (PolkaPdfBeside).
    var openNotes: () -> Void = {}
    /// «Падающие ноты» over the pages: the window opens over the notes, and its closing leads back here (PolkaPdfBeside).
    var openFalling: () -> Void = {}
    private var reading: Task<Void, Never>?
    /// The turn under way, for the speed tests: from the arrow to its pages at rest in view.
    private var turning: OSSignpostIntervalState?
    private var following: Set<AnyCancellable> = []

    init(piece: OpenPiece) {
        self.piece = piece
        sheet = PolkaPdfSheetLead(pdf: pdf)
        (panels, told, notes, takes) = (PolkaPanelsAway(), PolkaTold(), nil, PolkaTakes())
        stylus = PdfStylus(pdf, of: piece)
        takes?.wire(pdf: piece, page: { [pdf] in pdf.page })
        takes?.tell = { [told, text] in told.show(PolkaTakes.removed($0, text)) }
        if let takes { PolkaAwayTold.takes(takes, told, text: text).store(in: &following) }
        wireStylus()
    }

    /// The PDF kept in a piece with notes, with the notes' notices and whether the panels are away.
    init(over notes: PolkaPieceSession) {
        piece = notes.piece
        sheet = PolkaPdfSheetLead(pdf: pdf)
        (panels, told, self.notes, takes) = (notes.tools.panels, notes.told, notes, nil)
        stylus = PdfStylus(pdf, of: notes.piece)
        wireStylus()
    }

    /// The pages read, at the page left or the one asked for from the notes, and, with no notes, the metronome given the
    /// piece's tempo. The screen's `.task`, and over notes asked for as they land (`PolkaPdfBeside`); read once, and awaited by
    /// each who asks.
    func appeared() async {
        let reading = self.reading ?? Task { await read() }
        self.reading = reading
        await reading.value
    }

    private func read() async {
        // Over the notes the way here ends as the pages are at rest (`turned`): their page is known before they are shown.
        if notes == nil { pdf.$page.first { $0 > 0 }.sink { _ in PolkaSpeed.endOpening() }.store(in: &following) }
        pdf.rested = { [weak self] in self?.turned() }
        probe()
        // A field over the screen let the keyboard go («Сведения о пьесе»): the pages take the keys and the pedals back,
        // as the notes do.
        Typing.shared.$focus.map(\.editing).removeDuplicates().filter { !$0 }.receive(on: DispatchQueue.main)
            .sink { [pdf] _ in pdf.focusPages() }.store(in: &following)
        await pdf.load(piece: piece.id, beside: notes != nil, text: text)
        if notes == nil { Metronome.shared.load(piece: pdf.projectId) }
        if pdf.document == nil { PolkaSpeed.endOpening() }
    }

    /// The screen goes: the page is kept on this iPad, the last stroke is kept, the metronome stops, and the project file is written, which says when
    /// the piece was opened last («По дате открытия»), a take being recorded is kept; then `saved` is told the file, as after the notes' screen. `ended`:
    /// the screen writes the file no more.
    func disappeared(saved: @escaping @MainActor (URL) -> Void, ended: @escaping @MainActor () -> Void) {
        pdf.keepView()
        takes?.leave()
        Metronome.shared.stop()
        let id = piece.id
        let file = piece.file
        // Held until the last stroke is kept.
        let stylus = stylus
        Task {
            await stylus.leave()
            guard let file else { return }
            let written = (try? await ProjectFiles.save(piece: id, to: file)) != nil
            ended()
            if written { saved(file) }
        }
    }

    // MARK: - The pages

    /// The page an arrow brings into view, and whether there is one. With the last one's top `ahead` over the first, forward
    /// brings it whole and back the first (canvas PD-11).
    nonisolated static func next(forward: Bool, first: Int, last: Int, count: Int, ahead: Bool = false) -> Int? {
        if ahead { return forward ? last : first }
        let page = forward ? last + 1 : first - 1
        return (1...max(count, 1)).contains(page) ? page : nil
    }

    /// The page an arrow brings now.
    func next(forward: Bool) -> Int? {
        Self.next(forward: forward, first: pdf.page, last: pdf.lastPage, count: pdf.pageCount, ahead: pdf.ahead)
    }

    /// The pages in view once `page` is chosen: it first, or as they are where it is in view already; the last page shows
    /// with the one before it where two are in view. «Лентой», its row of `rows` pages.
    nonisolated static func landing(on page: Int, shown: ClosedRange<Int>, count: Int, rows: Int? = nil) -> ClosedRange<Int> {
        if shown.contains(page) { return shown }
        if let rows { return PdfTurn.row(of: page, across: rows, count: count) }
        let first = max(min(page, count - shown.count + 1), 1)
        return first...(first + shown.count - 1)
    }

    /// The pages in view once `page` is chosen now.
    func landing(on page: Int) -> ClosedRange<Int> {
        Self.landing(on: page, shown: pdf.inWhole, count: pdf.pageCount, rows: pdf.rows)
    }

    /// Opens the pages with `page` among them, chosen on the line of pages.
    func go(to page: Int) {
        let pages = landing(on: page)
        guard pdf.page > 0, pages != pdf.inView else { return }
        turning = PolkaSpeed.begin(PolkaSpeed.pageTurn)
        pdf.turn(to: pages.lowerBound)
    }

    /// Turns by the shelf's arrows or VoiceOver; nothing at an end (E-pdf-12), but a page enlarged by a pinch comes back to
    /// its size first, at an end too.
    func turn(forward: Bool) {
        let page = next(forward: forward)
        if page == nil, !pdf.zoomed { return }
        turning = page == nil ? nil : PolkaSpeed.begin(PolkaSpeed.pageTurn)
        if pdf.rows != nil, let page { return pdf.turn(to: page) }
        pdf.turn(forward ? 1 : -1, whole: true)
    }

    /// The pages are at rest: a turn under way has its answer, and the way here from the notes.
    private func turned() {
        PolkaSpeed.endOpening()
        PolkaViewCrossing.shared.arrive()
        sheet.rested()
        guard let turning else { return }
        PolkaSpeed.end(PolkaSpeed.pageTurn, turning)
        self.turning = nil
    }

    /// The pages in view: «1–2».
    nonisolated static func numbers(first: Int, last: Int) -> String {
        first < last ? "\(first)–\(last)" : "\(first)"
    }

    // MARK: - Sight-reading

    /// «Игра с листа» (canvas PD-14; brief 4.2.11): the metronome stops, a pinch's size goes and only
    /// the pages show, until its exit slider is slid to the end or Esc or Cmd+. is pressed.
    func startSightReading() {
        Metronome.shared.stop()
        pdf.restoreSize()
        if let notes { return notes.startSightReading() }
        PageViewModel.shared.choose(concert: true)
    }

    func endSightReading() {
        PageViewModel.shared.choose(concert: false)
    }

    // MARK: - The panels

    /// Whether the panels may go, sight-reading too: only with pages on the screen, whose touch brings them back.
    var mayHidePanels: Bool { pdf.document != nil && !contents.open }

    /// A touch of a page, which is paper everywhere (canvas PS-14), or Escape: the stylus's open palette closes, else the panels go or
    /// are back, but not by the palm beside the stylus nor while a finger writes. In sight-reading its cover has every touch, so this is
    /// Escape, which leaves it.
    func paperTouched() {
        if PageViewModel.shared.concert { return endSightReading() }
        if !stylus.hand.rests, stylus.palette.open != nil { return stylus.palette.close() }
        PolkaPencil.paperTouched(panels, by: stylus.hand, with: pencil)
    }

    /// The UI tests' probe reads these pages from here on. Changes `ScreensProbe`.
    func probe() {
        #if DEBUG
        ScreensProbe.pages = { [weak self] in self?.probed ?? "" }
        #endif
    }

    #if DEBUG
    /// The screen's state for the UI tests' probe (`ScreensProbe.pages`): the pages in view and how many there are,
    /// whether the panels are there, and the metronome.
    private var probed: String {
        let metronome = Metronome.shared
        return " page=\(pdf.page)-\(pdf.lastPage) of=\(pdf.pageCount) panels=\(panels.away ? 0 : 1) click=\(metronome.running ? 1 : 0) bpm=\(metronome.bpm)"
    }
    #endif
}
