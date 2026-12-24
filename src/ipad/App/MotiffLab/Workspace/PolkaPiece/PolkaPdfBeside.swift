import Combine
import Foundation

/// The PDF of a piece with notes, shown over them (kit rules, «У пьесы есть и PDF, и ноты, открыт PDF (PS-12)»; brief 4.2.1):
/// its pages' session, kept read while the piece is open, where each view opens after the other, and what brings the notes
/// back by itself. The PDF opens at the page with what the notes show, the notes at the page its pages were turned to; where
/// none was turned, each is as it was left. As rough as what is known of the pages: the bar each one starts with (`PageMap`).
@MainActor
final class PolkaPdfBeside: ObservableObject {
    /// The pages; nil for a piece with no PDF.
    private(set) var session: PolkaPdfSession?
    /// The page the two views last met at: the one the PDF was opened at, or the notes were brought to.
    private var met: Int?
    private var following: AnyCancellable?

    /// The pages made, with the notes' notices and panels, and both ways told to the switch. Once, as the screen appears.
    func wire(_ notes: PolkaPieceSession, _ materials: PolkaPieceMaterials) {
        guard session == nil, let pages = materials.pages else { return }
        let session = PolkaPdfSession(over: notes, pages: pages)
        self.session = session
        materials.opensPdf = { [weak self, weak notes] in
            guard let self, let notes else { return }
            let place = notes.score.selectionModel.selection.map { $0.onset..<$0.end }
            met = Self.page(pages, sound: notes.playing ? notes.player.tick : nil, place: place, view: notes.inView, met: met)
            // Else at the pages last on the screen; not read yet, where they were left.
            if let page = met ?? (session.pdf.page > 0 ? session.pdf.page : nil) { session.pdf.open(at: page) }
        }
        materials.leavesPdf = { [weak self, weak notes] in
            guard let self, let notes, !notes.playing, session.pdf.page > 0,
                  let tick = Self.tick(pages, met: met, shown: session.pdf.page...max(session.pdf.page, session.pdf.lastPage)) else { return }
            met = session.pdf.page
            await notes.score.reveal(tick)
        }
        let back = { [weak self, weak materials] in if let self, let materials { showChange(materials) } }
        notes.tools.acts.toNotes = back
        // What only the notes can show, chosen in a panel beside the pages: a new place, «Крупно», hidden notes. The place a
        // piece opens with is no change (`PolkaPieceAsLeft.leaving`).
        let tools = notes.tools
        following = Publishers.Merge3(
            notes.score.selectionModel.$selection.removeDuplicates().dropFirst().filter { [weak notes] in $0 != nil && notes?.offers.asLeft.leaving != nil }.map { _ in },
            tools.rhythm.$open.filter { $0 }.map { _ in },
            tools.hiding.closed.objectWillChange.receive(on: DispatchQueue.main).filter { [weak tools] in tools?.hiding.hidden == true }.map { _ in })
            .sink { _ in back() }
    }

    /// The notes show again where their change took them, not at the page of the PDF.
    private func showChange(_ materials: PolkaPieceMaterials) {
        guard materials.on == .pdf, let session else { return }
        met = session.pdf.page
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

    /// Where the notes come back from the pages `shown`: the start of the first; nil: where they were, while no page was
    /// turned, or where nothing is known of the pages. A view opened at the page the two `met` at starts with it; only the
    /// last pair of two side by side may start before it.
    nonisolated static func tick(_ pages: PageMap, met: Int?, shown: ClosedRange<Int>) -> Double? {
        guard pages.starts.count > 1 else { return nil }
        if let met, met == shown.lowerBound || (shown.contains(met) && shown.upperBound >= pages.starts.count) { return nil }
        return pages.start(of: shown.lowerBound)
    }
}
