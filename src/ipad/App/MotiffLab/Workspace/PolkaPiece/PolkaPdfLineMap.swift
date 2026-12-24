import CoreGraphics

/// Where a PDF's pages stand on the line over the shelf, `width` wide (PolkaPdfStrip): to twelve pages a line for each with
/// its number (canvas PS-09), more on one line with a tick where each page starts (canvas PD-07, `ruled`).
struct PolkaPdfLineMap {
    /// A number over the line: its words, the middle of its place across, and whether it is of the pages in view.
    struct Mark: Equatable {
        let words: String
        let x: CGFloat
        let inView: Bool
    }

    let count: Int
    /// The pages in view; nil while there is none to show, the file not on this iPad (canvas PD-03).
    let shown: ClosedRange<Int>?
    let ruled: Bool
    /// From the start of one page to the start of the next, the gap between two, and where the first starts.
    let step: CGFloat
    let gap: CGFloat
    let start: CGFloat

    init(count: Int, shown: ClosedRange<Int>?, width: CGFloat) {
        self.count = max(count, 1)
        self.shown = shown
        ruled = count > PolkaMeasure.stripPagesNumbered
        start = ruled ? PolkaSpace.xxl : PolkaMeasure.stripPageInset
        let room = max(width - 2 * start, 0)
        gap = ruled ? 0 : min(PolkaMeasure.stripPageGap, room / CGFloat(self.count) / 2)
        step = (room + gap) / CGFloat(self.count)
    }

    /// The line of a page.
    func line(_ page: Int) -> ClosedRange<CGFloat> {
        let from = start + CGFloat(page - 1) * step
        return from...(from + max(step - gap, 0))
    }

    /// The middle of the pages' lines.
    func middle(_ pages: ClosedRange<Int>) -> CGFloat {
        (line(pages.lowerBound).lowerBound + line(pages.upperBound).upperBound) / 2
    }

    /// The page under a finger `x` across, the first or the last past an end.
    func page(at x: CGFloat) -> Int {
        guard step > 0 else { return 1 }
        return min(max(Int(((x - start + gap / 2) / step).rounded(.down)) + 1, 1), count)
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

    var marks: [Mark] {
        guard ruled else {
            return (1...count).map { Mark(words: String($0), x: middle($0...$0), inView: shown?.contains($0) == true) }
        }
        // The pages in view, the first and the last come before a round number that has no room beside them.
        var marks = shown.map { [Mark(words: PolkaPdfSession.numbers(first: $0.lowerBound, last: $0.upperBound), x: middle($0), inView: true)] } ?? []
        for page in [1, count] + round.dropFirst().dropLast() {
            let mark = Mark(words: String(page), x: middle(page...page), inView: false)
            if marks.allSatisfy({ abs($0.x - mark.x) >= PolkaSize.touchMin }) { marks.append(mark) }
        }
        return marks
    }
}
