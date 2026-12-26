import CoreGraphics

/// Where pages stand on the line over the shelf, `width` wide, a PDF's (PolkaPdfStrip) or the notes' (PolkaPieceStrip, «Стр.»): to
/// twelve pages a line for each with its number (canvas PS-09, IN-20), more on one line with a tick where each page starts (canvas
/// PD-07, `ruled`).
struct PolkaPagesLineMap {
    /// A number over the line: its words, the middle of its place across, and whether it is of the pages in view.
    struct Mark: Equatable {
        let words: String
        let x: CGFloat
        let inView: Bool
    }

    /// The pages in view; nil while there is none to show, the file not on this iPad (canvas PD-03).
    let shown: ClosedRange<Int>?
    let ruled: Bool
    /// Each page's line, from the first.
    private let lines: [ClosedRange<CGFloat>]
    /// How far apart two pages start, of the notes' on average.
    private let step: CGFloat

    /// A PDF's pages, each as long as the others.
    init(count: Int, shown: ClosedRange<Int>?, width: CGFloat) {
        let count = max(count, 1)
        let ruled = count > PolkaMeasure.stripPagesNumbered
        let start = ruled ? PolkaSpace.xxl : PolkaMeasure.stripPageInset
        let room = max(width - 2 * start, 0)
        let gap = ruled ? 0 : min(PolkaMeasure.stripPageGap, room / CGFloat(count) / 2)
        let step = (room + gap) / CGFloat(count)
        self.init(starts: (0...count).map { start + CGFloat($0) * step }, gap: gap, shown: shown)
    }

    /// The notes' pages, each as long as its music: `starts` across, and where the last one ends (canvas IN-20); the open line's cells
    /// have each its whole length (canvas IN-20b).
    init(starts: [CGFloat], shown: ClosedRange<Int>?, open: Bool = false) {
        let apart = !open && starts.count - 1 <= PolkaMeasure.stripPagesNumbered
        self.init(starts: starts, gap: apart ? PolkaMeasure.stripMusicPageGap : 0, shown: shown)
    }

    /// `starts` are where each page starts and where one after the last would.
    private init(starts: [CGFloat], gap: CGFloat, shown: ClosedRange<Int>?) {
        let count = max(starts.count - 1, 1)
        lines = zip(starts, starts.dropFirst()).map { $0...max($1 - gap, $0) }
        step = (starts[starts.count - 1] - starts[0]) / CGFloat(count)
        ruled = count > PolkaMeasure.stripPagesNumbered
        self.shown = shown.map { $0.clamped(to: 1...count) }
    }

    var count: Int { lines.count }

    /// The line of a page.
    func line(_ page: Int) -> ClosedRange<CGFloat> { lines[page - 1] }

    /// The middle of the pages' lines.
    func middle(_ pages: ClosedRange<Int>) -> CGFloat {
        (line(pages.lowerBound).lowerBound + line(pages.upperBound).upperBound) / 2
    }

    /// The page under a finger `x` across, the first or the last past an end; between two lines, the nearer.
    func page(at x: CGFloat) -> Int {
        let later = zip(lines, lines.dropFirst()).prefix { x >= ($0.upperBound + $1.lowerBound) / 2 }
        return later.count + 1
    }

    /// The pages with a longer tick and, where they have room, a number: the first, the last and the round ones between, every
    /// tenth, or every twentieth, fortieth… in a PDF of so many pages that these would stand on each other (E-pdf-13).
    var round: [Int] {
        var every = PolkaMeasure.stripPagesRound
        while every < count, CGFloat(every) * step < PolkaSize.touchMin { every *= 2 }
        return Array(Set([1, count] + stride(from: every, through: count, by: every))).sorted()
    }

    /// Whether every page's tick is far enough from the next to be seen; else the round ones' alone.
    var ticksEach: Bool { step >= PolkaSpace.xs }

    /// The numbers over the line, none on another: those of the pages in view, of the first and of the last come before the rest.
    var marks: [Mark] {
        var marks: [Mark] = []
        func add(_ words: String, _ pages: ClosedRange<Int>, inView: Bool, apart: CGFloat) {
            let mark = Mark(words: words, x: middle(pages), inView: inView)
            if marks.allSatisfy({ abs($0.x - mark.x) >= apart }) { marks.append(mark) }
        }
        if ruled {
            if let shown { add(PolkaPdfSession.numbers(first: shown.lowerBound, last: shown.upperBound), shown, inView: true, apart: 0) }
            for page in [1, count] + round.dropFirst().dropLast() { add(String(page), page...page, inView: false, apart: PolkaSize.touchMin) }
        } else {
            let seen = shown.map { Array($0) } ?? []
            for page in seen { add(String(page), page...page, inView: true, apart: 0) }
            for page in [1, count] + (1...count) where !seen.contains(page) { add(String(page), page...page, inView: false, apart: PolkaSpace.lg) }
        }
        return marks.sorted { $0.x < $1.x }
    }
}
