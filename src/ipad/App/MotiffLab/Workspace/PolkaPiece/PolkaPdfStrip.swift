import SwiftUI

/// A PDF's strip over the shelf (canvas PS-09, PS-16): one line for each page, its number over it, the pages in view in
/// `ink`. Many pages, whose numbers would stand on each other, have every second, fourth, eighth… number, and the pages
/// in view always theirs (E-pdf-13). It says what the shelf's middle does, so VoiceOver passes it by.
struct PolkaPdfStrip: View {
    @ObservedObject var pdf: PdfController

    /// A number over the lines: its words, the middle of its place across the strip, and whether it is of the pages in view.
    struct Mark: Equatable {
        let words: String
        let x: CGFloat
        let inView: Bool
    }

    /// Where the pages' lines and numbers stand on a strip `width` wide.
    struct Map {
        let count: Int
        let shown: ClosedRange<Int>
        /// From the start of one line to the start of the next, the gap between two, and where the first starts.
        let step: CGFloat
        let gap: CGFloat
        let start = PolkaMeasure.stripPageInset

        init(count: Int, shown: ClosedRange<Int>, width: CGFloat) {
            self.count = count
            self.shown = shown
            let room = max(width - 2 * start, 0)
            gap = min(PolkaMeasure.stripPageGap, room / CGFloat(max(count, 1)) / 2)
            step = (room + gap) / CGFloat(max(count, 1))
        }

        /// A page's line, from its start to its end.
        func line(_ page: Int) -> ClosedRange<CGFloat> {
            let from = start + CGFloat(page - 1) * step
            return from...(from + max(step - gap, 0))
        }

        private func middle(_ pages: ClosedRange<Int>) -> CGFloat {
            (line(pages.lowerBound).lowerBound + line(pages.upperBound).upperBound) / 2
        }

        var marks: [Mark] {
            let room = PolkaSize.touchMin
            guard step < room else {
                return (1...max(count, 1)).map { Mark(words: String($0), x: middle($0...$0), inView: shown.contains($0)) }
            }
            let now = Mark(words: PolkaPdfSession.numbers(first: shown.lowerBound, last: shown.upperBound), x: middle(shown), inView: true)
            var every = 2
            while CGFloat(every) * step < room { every *= 2 }
            return stride(from: every, through: count, by: every).map { Mark(words: String($0), x: middle($0...$0), inView: false) }
                .filter { abs($0.x - now.x) >= room } + [now]
        }
    }

    var body: some View {
        Canvas { context, size in
            guard pdf.page > 0 else { return }
            let map = Map(count: pdf.pageCount, shown: pdf.page...max(pdf.page, pdf.lastPage), width: size.width)
            let y = size.height - PolkaSpace.sm
            for page in 1...map.count {
                let line = map.line(page)
                let inView = map.shown.contains(page)
                let path = Path { path in
                    path.move(to: CGPoint(x: line.lowerBound, y: y))
                    path.addLine(to: CGPoint(x: line.upperBound, y: y))
                }
                context.stroke(path, with: .color(inView ? PolkaColor.ink : PolkaColor.controlBorder),
                               style: StrokeStyle(lineWidth: inView ? PolkaMeasure.stripPageShown : PolkaMeasure.stripPageLine, lineCap: .round))
            }
            for mark in map.marks {
                let words = Text(mark.words).font((mark.inView ? PolkaType.labelSm.bolder : PolkaType.pageNumber).fixedFont)
                    .foregroundStyle(mark.inView ? PolkaColor.ink : PolkaColor.textMuted)
                context.draw(words, at: CGPoint(x: mark.x, y: y - PolkaSpace.xs), anchor: .bottom)
            }
        }
        .frame(height: PolkaSize.stripRest)
        .background(PolkaColor.paper)
        .accessibilityHidden(true)
        .polkaAwayWithPanels()
    }
}
