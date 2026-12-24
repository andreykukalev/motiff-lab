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
    private var following: AnyCancellable?

    init(_ notes: PolkaPieceSession, _ pdf: PdfController, _ pages: PageMap) {
        self.notes = notes
        self.pdf = pdf
        self.pages = pages
        guard known else { return }
        // Read once both are set: a start from the pages in view is told as playing before its tick is.
        following = notes.$playing.combineLatest(notes.player.$tick).receive(on: DispatchQueue.main)
            .map { [weak notes] _ in notes.flatMap { $0.playing ? pages.page(of: $0.player.tick) : nil } }
            .removeDuplicates().compactMap { $0 }
            .sink { [weak self] page in self?.follow(to: page) }
    }

    /// Whether it is known which bars the pages have.
    private var known: Bool { pages.starts.count > 1 }

    /// The sound came to another `page`, or started on it: the pages turn to it unless it is in view. Until it comes to the
    /// next one the musician may turn away.
    private func follow(to page: Int) {
        guard pdf.page > 0 else { return }
        if (pdf.page...max(pdf.page, pdf.lastPage)).contains(page) { return came(pdf.page) }
        pdf.go(to: page)
        came(page)
    }

    /// Play or pause, by the shelf or Space: the place, or with none the piece from the cursor. A cursor on none of the pages
    /// in view goes to the start of the first of them, for what is looked at to sound. Changes the player.
    func play() {
        if let start = startInView { notes.player.apply(.place(start)) }
        notes.play()
    }

    private var startInView: Double? {
        guard known, notes.player.state == .stopped, !notes.tools.takes.counting, notes.score.selectionModel.selection == nil else { return nil }
        return Self.start(pages, cursor: notes.player.tick, shown: pdf.page...max(pdf.page, pdf.lastPage))
    }

    /// Where the sound starts with the pages `shown` in view: the start of the first; nil: at the `cursor`, which is on them.
    nonisolated static func start(_ pages: PageMap, cursor: Double, shown: ClosedRange<Int>) -> Double? {
        guard shown.lowerBound > 0, !shown.contains(pages.page(of: cursor)) else { return nil }
        return pages.start(of: shown.lowerBound)
    }
}
