import Combine
import Foundation

/// The notes' sound while the pages of the piece's PDF stand over them (kit rules, «У пьесы есть и PDF, и ноты, открыт PDF
/// (PS-12)»: the working notes sound, the pages turn by themselves). It turns the pages after the sound and starts the sound
/// from the pages. It knows the page and not the bar: the bar each page starts with is all there is (`PageMap`).
@MainActor
final class PolkaPdfSound {
    private let notes: PolkaPieceSession
    private let pdf: PdfController
    private let pages: PageMap
    /// Told the first page in view once the sound came to a page: the notes, which follow the sound too, are on the same pages.
    var came: (Int) -> Void = { _ in }
    /// The pages in view when last told; nil before the first since the PDF was opened.
    private var inView: ClosedRange<Int>?
    private var following: Set<AnyCancellable> = []

    init(_ notes: PolkaPieceSession, _ pdf: PdfController, _ pages: PageMap) {
        self.notes = notes
        self.pdf = pdf
        self.pages = pages
        guard known else { return }
        notes.playsFrom = { [weak self] in self?.startInView }
        // Both are read once they are set: a start from the pages in view is told as playing before its tick is, the first
        // page in view before the last.
        notes.$playing.combineLatest(notes.player.$tick).receive(on: DispatchQueue.main)
            .map { [weak self] _ in self?.sounding }.removeDuplicates().compactMap { $0 }
            .sink { [weak self] page in self?.follow(to: page) }.store(in: &following)
        pdf.$page.combineLatest(pdf.$lastPage).receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.viewed() }.store(in: &following)
    }

    /// The page that sounds; nil while nothing does.
    private var sounding: Int? { notes.playing ? pages.page(of: notes.player.tick) : nil }

    /// Whether it is known which bars the pages have.
    private var known: Bool { pages.starts.count > 1 }

    /// The sound came to another `page`, or started on it: the pages turn to it unless it is in view. Until it comes to the
    /// next one the musician may turn away.
    private func follow(to page: Int) {
        // Not read yet: it opens there.
        guard pdf.page > 0 else { return pdf.open(at: page) }
        if pdf.inWhole.contains(page) { return came(pdf.page) }
        pdf.go(to: page)
        came(page)
    }

    /// The PDF opens again from the notes, on a page of its own: the pages of the view before are no longer in view.
    func opens() { inView = nil }

    /// Other pages came into view. One page in place of two may leave out the one that sounds: it comes back, but not after
    /// a turn by hand. As the iPad is turned upright so does the one the sound was paused on, where Play goes on; beside a
    /// panel the first of the two stays (kit rules, «PDF: все состояния», «Рядом с боковой панелью»).
    private func viewed() {
        guard pdf.page > 0 else { return }
        let was = inView, now = pdf.inWhole
        inView = now
        let page = pages.page(of: notes.player.tick)
        guard let was, was.count != now.count, was.contains(page) else { return }
        if notes.playing { follow(to: page) } else if !pdf.besidePanel, !now.contains(page) { pdf.go(to: page) }
    }

    /// Where Play starts over the pages with no place chosen (`PolkaPieceSession.playsFrom`).
    private var startInView: Double? {
        guard notes.score.cover == .pdf, notes.score.selectionModel.selection == nil else { return nil }
        // Paused on the second of two pages with the first alone beside a panel: from the pause, and the page comes.
        if pdf.inViewOrPair.contains(pages.page(of: notes.player.tick)) { return nil }
        return Self.start(pages, cursor: notes.player.tick, shown: pdf.inView)
    }

    /// Where the sound starts with the pages `shown` in view: the start of the first; nil: at the `cursor`, which is on them.
    nonisolated static func start(_ pages: PageMap, cursor: Double, shown: ClosedRange<Int>) -> Double? {
        guard shown.lowerBound > 0, !shown.contains(pages.page(of: cursor)) else { return nil }
        return pages.start(of: shown.lowerBound)
    }
}
