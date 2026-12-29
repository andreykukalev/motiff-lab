/// Two pages side by side and the one that takes their place, as a panel opens beside it or the iPad is turned upright, and
/// whether the musician turned a page: until they do, the two come back with the room for them (kit rules, «PDF: все
/// состояния», «Рядом с боковой панелью»).
struct PdfPair {
    /// Whether the musician turned a page since the view was made; no turn of the iPad is one.
    private(set) var turned = false
    /// Whether a panel stands beside the pages.
    private(set) var beside = false
    /// The first of the two; nil while two show, and once the musician turned a page.
    private var first: Int?
    /// Both as they were before the finger now on the pages began to scroll them; nil once that is settled.
    private var before: (turned: Bool, first: Int?)?

    /// The two while `page`, one of them, stands for both; else nil.
    private func two(with page: Int) -> ClosedRange<Int>? {
        first.map { $0...$0 + 1 }.flatMap { $0.contains(page) ? $0 : nil }
    }

    /// The musician chose other pages than those in view, by a turn or, while they scroll, by the finger.
    mutating func turnedByHand() {
        before = (turned, first)
        turned = true
        first = nil
    }

    /// The finger only touched the pages, which came back: it chose none.
    mutating func cameBack() {
        guard let before else { return }
        (turned, first) = before
        self.before = nil
    }

    /// Whether a panel is `beside` the pages, told before they are laid out.
    mutating func stands(beside: Bool) {
        self.beside = beside
    }

    /// The page to begin with as the view goes from one `size` to another with the page `shown` first: the first of the two
    /// where `shown` is one of them, else `shown`.
    mutating func begins(with shown: Int, from old: PageViewSettings.Size?, to size: PageViewSettings.Size?) -> Int {
        let two = size == .two ? self.two(with: shown)?.lowerBound : nil
        first = old == .two && size == .page ? shown : nil
        before = nil
        return two ?? shown
    }
}
