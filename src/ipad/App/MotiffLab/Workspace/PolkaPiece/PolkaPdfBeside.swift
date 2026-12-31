import Combine
import Foundation

/// The PDF of a piece with notes, shown over them (kit rules, «У пьесы есть и PDF, и ноты, открыт PDF (PS-12)»; brief 4.2.1):
/// its pages' session, kept read while the piece is open, where each view opens after the other, and what brings the notes
/// back by itself. Each opens with the line in view of the other at its height (`PolkaPdfSameLine`); where the lines of the PDF
/// are not known, the PDF at the page with what the notes show and the notes at the page its pages were turned to, by the
/// bar each one starts with (`PageMap`). Where the pages were not moved, the notes are as they were left. A bar in doubt or a
/// page not read, touched in the notes, opens the PDF at its own page.
@MainActor
final class PolkaPdfBeside: ObservableObject {
    /// The pages; nil for a piece with no PDF.
    @Published private(set) var session: PolkaPdfSession?
    /// The page the two views last met at: the one the PDF was opened at, or the notes were brought to.
    private(set) var met: Int?
    /// The page the PDF is being opened at from what is in doubt in the notes (`ScoreDoubts`).
    private var asked: Int?
    /// The piece opened on its PDF, and the notes have not shown yet: they come at the line in view, moved or not, but from
    /// their beginning where the pages stand at theirs.
    private var apart = false
    /// The notes come back for a change made in them: where it took them they stay.
    private var changed = false
    private var line: PolkaPdfSameLine?
    private var following: Set<AnyCancellable> = []
    private let makeLine: @MainActor (PolkaPieceSession, PdfController, PageMap) -> PolkaPdfSameLine

    init(line makeLine: @escaping @MainActor (PolkaPieceSession, PdfController, PageMap) -> PolkaPdfSameLine = { notes, pdf, pages in
        PolkaPdfSameLine(ScoreLines(notes.score), pdf, pages: pages) { [core = PieceCore(piece: notes.piece.id)] in await core.lines().value?.paper }
    }) {
        self.makeLine = makeLine
    }

    /// The pages made, with the notes' notices and panels, and both ways told to the switch. Once, as the screen appears.
    func wire(_ notes: PolkaPieceSession, _ materials: PolkaPieceMaterials) {
        guard session == nil, let pages = materials.pages else { return }
        let session = PolkaPdfSession(over: notes)
        self.session = session
        apart = materials.on == .pdf
        #if DEBUG
        ScreensProbe.pdfOverNotes = { [weak materials] in materials?.on == .pdf ? materials?.piece.id : nil }
        #endif
        let line = makeLine(notes, session.pdf, pages)
        self.line = line
        materials.opensPdf = { [weak self, weak notes] in
            if let self, let notes { await opens(session, from: notes, pages) }
        }
        session.openNotes = { [weak materials] in materials?.showNotes() }
        session.openFalling = { [weak self, weak session, weak notes, weak materials] in
            if let self, let session, let notes, let materials { openFalling(from: session.pdf, notes, materials, pages) }
        }
        materials.leavesPdf = { [weak self, weak notes] in
            // «Открыть ноты» is done, whichever way they come.
            if let told = notes?.told, told.notice?.offer == .openNotes { told.close() }
            if let self, let notes { await leaves(session.pdf, to: notes, pages) }
        }
        // The PDF is read as the notes land, for the switch to know where its lines lie; then the lines of the page to be asked
        // for next: the one in view, and the one the notes stand on.
        Publishers.Merge(session.pdf.$page.removeDuplicates(), notes.score.drawnPlaces.sheet.$shown.compactMap { $0.map { pages.page(of: $0.lines.lowerBound) } }.removeDuplicates())
            .receive(on: DispatchQueue.main).sink { [weak line, weak session] page in
                guard page > 0 else { return }
                Task { [weak line, weak session] in
                    await session?.appeared()
                    line?.readAhead(page)
                }
            }.store(in: &following)
        notes.score.doubts.reach(ScoreDoubts.Pdf(page: { pages.page(of: $0) }, open: { [weak self, weak materials] page in
            guard let materials, materials.on != .pdf else { return }
            self?.asked = page
            materials.showPdf()
        }, pictures: { [piece = notes.piece.id] pages in
            await PdfPictures.urls(ofPages: pages, in: piece, width: PolkaPdfMeasure.unreadLineLeast * 2)
        }))
        let back = { [weak self, weak materials] in if let self, let materials { showChange(materials) } }
        notes.tools.acts.toNotes = back
        // What only the notes can show, chosen in a panel beside the pages: a new place, hidden notes. The place a
        // piece opens with is no change (`PolkaPieceAsLeft.leaving`).
        let tools = notes.tools
        Publishers.Merge(
            notes.score.selectionModel.$selection.removeDuplicates().dropFirst().filter { [weak notes] in $0 != nil && notes?.offers.asLeft.leaving != nil }.map { _ in },
            tools.hiding.closed.objectWillChange.receive(on: DispatchQueue.main).filter { [weak tools] in tools?.hiding.hidden == true }.map { _ in })
            .sink { _ in back() }.store(in: &following)
    }

    /// The window «Падающие ноты» opened over the pages: over the notes, which come back for it, from the page in view where no
    /// place is chosen and the sound's line stands on a page not in view, and closed it leads back to the pages. Its place, not the pages', is what the
    /// notes then stand at. Moves the cursor there.
    private func openFalling(from pdf: PdfController, _ notes: PolkaPieceSession, _ materials: PolkaPieceMaterials, _ pages: PageMap) {
        var start: Double?
        if notes.score.selectionModel.selection == nil, pages.starts.count > 1, pdf.page > 0, !pdf.inView.contains(pages.page(of: notes.player.tick)) {
            let tick = pages.start(of: pdf.page)
            notes.player.apply(.place(tick))
            start = tick
        }
        showChange(materials)
        notes.tools.window.present(at: start) { [weak materials] in materials?.showPdf() }
    }

    /// The PDF comes: at the page asked for, else at the line in view, else at the page, by its first bar.
    private func opens(_ session: PolkaPdfSession, from notes: PolkaPieceSession, _ pages: PageMap) async {
        await session.appeared()
        let sound = notes.playing ? notes.player.tick : nil
        let place = notes.score.selectionModel.selection.map { $0.onset..<$0.end }
        let seen = asked == nil ? await line?.start(sound: sound, place: Self.chosen(in: notes)) : nil
        // What is in doubt may be touched meanwhile.
        let start = asked == nil ? seen : nil
        met = asked ?? start?.page ?? Self.page(pages, sound: sound, place: place, view: notes.score.drawnPlaces.sheet.shown?.lines, met: met)
        asked = nil
        if let start { return session.pdf.open(at: start) }
        // Else at the pages last on the screen; not read yet, where they were left.
        if let page = met ?? (session.pdf.page > 0 ? session.pdf.page : nil) { session.pdf.open(at: page) }
    }

    /// The notes come back from `pdf`, where the sound has them if the Assistant's answer plays it: at the line in the middle of its view, else at
    /// the page turned to; as they were where nobody moved the pages, and where a change made in the notes took them. Notes not shown
    /// yet stand at their beginning, and stay there under pages at theirs.
    private func leaves(_ pdf: PdfController, to notes: PolkaPieceSession, _ pages: PageMap) async {
        defer { (apart, changed) = (false, false) }
        guard !notes.playing, pdf.page > 0 else { return }
        if !changed, apart ? !pdf.atStart : pdf.moved {
            if await line?.bringNotes() == true {
                met = pdf.page
            } else if let tick = Self.tick(pages, turned: pdf.turned || apart, shown: pdf.inView, of: pdf.pageCount, met: met) {
                met = pdf.page
                await PolkaCarriedScore(score: notes.score).still { await notes.score.reveal(tick) }
            }
        }
        line?.part(place: Self.chosen(in: notes))
    }

    /// The place chosen in the notes, and whether they show it.
    private static func chosen(in notes: PolkaPieceSession) -> PolkaPdfSameLine.Place {
        guard let place = notes.score.selectionModel.selection.map({ $0.onset..<$0.end }) else { return .init() }
        return .init(chosen: place.lowerBound, shown: notes.score.drawnPlaces.sheet.shown?.lines.overlaps(place) == true ? place.lowerBound : nil)
    }

    /// The notes show again where their change took them, not at the page of the PDF.
    private func showChange(_ materials: PolkaPieceMaterials) {
        guard materials.on == .pdf, let session else { return }
        met = session.pdf.page
        changed = true
        materials.showNotes()
    }

    /// The page the PDF opens at from the notes: with the sound while it plays, else with the place while the notes show
    /// it, else the page last `met` while the notes still show its start, else with the first bar they show. nil: as it was
    /// left, where nothing is known of its pages or of the notes' view.
    nonisolated static func page(_ pages: PageMap, sound: Double?, place: Range<Double>?, view: Range<Double>?, met: Int?) -> Int? {
        guard pages.starts.count > 1 else { return nil }
        if let sound { return pages.page(of: sound) }
        guard let view else { return nil }
        if let place, place.overlaps(view) { return pages.page(of: place.lowerBound) }
        if let met, view.contains(pages.start(of: met)) { return met }
        return pages.page(of: view.lowerBound)
    }

    /// Where the notes come back from the pages `shown` of `count`: the start of the first, once a page was `turned`; nil:
    /// where they were, with none turned, with the view the two `met` in again (or met now, `showChange`; the last page
    /// shows with the one before it), or with nothing known of the pages.
    nonisolated static func tick(_ pages: PageMap, turned: Bool, shown: ClosedRange<Int>, of count: Int, met: Int?) -> Double? {
        let start = met.map { min($0, count - shown.count + 1) }
        return turned && shown.lowerBound != start && pages.starts.count > 1 ? pages.start(of: shown.lowerBound) : nil
    }
}
