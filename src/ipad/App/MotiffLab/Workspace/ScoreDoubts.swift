import Foundation

/// What the reading of a piece's PDF left in doubt (kit rules, «PDF: все состояния», «Ноты из PDF»; canvas PD-18): the bars
/// that may be wrong and the pages not read, at their place in the notes. The page draws them (page-doubts.ts,
/// page-unread.ts), the piece's strip marks them and VoiceOver says them; a touch opens the piece's PDF there.
@MainActor
final class ScoreDoubts: ObservableObject {
    /// Pages of the PDF not read, one after another, that have one place in the notes.
    struct Unread: Equatable {
        private(set) var pages: [Int]
        /// The bar beside the place, and its start.
        let bar: Int
        let tick: Double
        /// The place is after the bar, the notes' last, rather than before it.
        let after: Bool

        /// The `pages` at their places, in order.
        static func placed(_ pages: [UnreadPage]) -> [Unread] {
            pages.reduce(into: []) { places, page in
                if let last = places.last, (last.tick, last.after) == (page.tick, page.after) {
                    places[places.count - 1].pages.append(page.page)
                } else {
                    places.append(Unread(pages: [page.page], bar: page.bar, tick: page.tick, after: page.after))
                }
            }
        }
    }

    /// The piece's PDF as the doubts need it (PolkaPdfBeside).
    struct Pdf {
        /// The page with a place of the notes.
        let page: @MainActor (Double) -> Int
        /// Shows the PDF at a page.
        let open: @MainActor (Int) -> Void
        /// The pictures of pages as data URLs, by page, of those that have one.
        let pictures: @MainActor ([Int]) async -> [Int: String]
    }

    /// The bars whose notes may be wrong, in order.
    @Published private(set) var bars: [CheckShelf.DoubtfulBar] = []
    @Published private(set) var unread: [Unread] = []
    /// Nil where the piece has no PDF beside its notes: the doubts show and open nothing.
    private var pdf: Pdf?
    /// The unread pages' pictures, by page, once each is drawn.
    private var pictures: [Int: String] = [:]
    /// The pictures being drawn, which nothing waits for.
    private var drawing: Task<Void, Never>?
    /// The page of the notes they were last drawn on.
    private var sheet: ScorePage?
    private let text = UIText.current

    // MARK: - On the page

    /// Draws the bars and the pages not read on `sheet`. Changes `bars` and `unread`.
    func show(_ bars: [CheckShelf.DoubtfulBar], _ pages: [UnreadPage], on sheet: ScorePage) async {
        let places = Unread.placed(pages)
        if bars != self.bars { self.bars = bars }
        if places != unread { unread = places }
        self.sheet = sheet
        await draw()
    }

    /// The piece's PDF, which the doubts open; what is drawn is drawn again with its buttons.
    func reach(_ pdf: Pdf) {
        self.pdf = pdf
        Task { await draw() }
    }

    /// At once without the pictures not made yet. Starts their drawing, which draws again once they are there.
    private func draw() async {
        guard let sheet else { return }
        await sheet.send(.checks, marks)
        let waiting = unread.compactMap(\.pages.first).filter { pictures[$0] == nil }
        guard let pdf, drawing == nil, !waiting.isEmpty else { return }
        drawing = Task { [weak self] in
            let drawn = await pdf.pictures(waiting)
            guard let self else { return }
            drawing = nil
            guard !drawn.isEmpty else { return }
            pictures.merge(drawn) { _, new in new }
            await draw()
        }
    }

    /// What the page draws (page-tool-marks.ts, `PageDoubt`, `PageUnread`).
    var marks: [String: Any] {
        let doubtful = bars.map { bar -> [String: Any] in
            var mark: [String: Any] = ["bar": bar.bar, "tick": bar.span.lowerBound]
            if pdf != nil { mark["label"] = words(barsText(bar.bar, bar.bar, text), bar: bar.bar) }
            return mark
        }
        let places = unread.map { place -> [String: Any] in
            let words = UnreadPage.words(place.pages, text)
            let title = words.prefix(1).uppercased() + words.dropFirst()
            let silent = text[pdf == nil ? "polkaPdf.doubt.silent.alone" : "polkaPdf.doubt.silent"]
            var mark: [String: Any] = ["page": place.pages[0], "tick": place.tick, "after": place.after, "title": title, "text": silent]
            if pdf != nil { mark["open"] = text["polkaPdf.doubt.open"] }
            if let picture = pictures[place.pages[0]] { mark["picture"] = picture }
            return mark
        }
        return ["doubtful": doubtful, "unread": places]
    }

    // MARK: - In words

    /// A bar's name with what is in doubt at it: «такт 5 под вопросом», «такт 9, перед ним страница 5 не прочитана».
    func words(_ name: String, bar: Int) -> String {
        let said = bars.contains { $0.bar == bar } ? text.format("polkaPdf.doubt.bar", name) : name
        return unread.filter { $0.bar == bar }.reduce(said) { said, place in
            text.format(place.after ? "polkaPdf.doubt.after" : "polkaPdf.doubt.before", said, UnreadPage.words(place.pages, text))
        }
    }

    // MARK: - The PDF

    /// The page of the PDF with what is in doubt at a bar; nil with nothing in doubt there, or no PDF.
    func page(ofBar bar: Int) -> Int? {
        guard let pdf else { return nil }
        return bars.first { $0.bar == bar }.map { pdf.page($0.span.lowerBound) } ?? unread.first { $0.bar == bar }?.pages.first
    }

    func open(_ page: Int) {
        pdf?.open(page)
    }

    /// A bar's number or the button of the pages not read touched on the page: the PDF opens there.
    func took(_ event: PageEvent) {
        switch event {
        case .checkFlag(let bar): if let page = page(ofBar: bar) { open(page) }
        case .unreadPage(let page): open(page)
        default: break
        }
    }
}
