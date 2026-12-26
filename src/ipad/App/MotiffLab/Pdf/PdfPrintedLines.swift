/// The printed lines of the PDF the notes were read from (`LinesAnswer.paper`), by its pages: which line has a place in the
/// notes, and which bars a line has. Where they lie on the paper is `PdfStaves`'s.
struct PdfPrintedLines: Equatable, Sendable {
    /// A line: its page, from 1, and its number on that page, from 0.
    struct Line: Equatable, Sendable {
        let page: Int
        let number: Int
    }

    /// Where each line starts in the notes, in ticks.
    let starts: [Double]
    let pages: PageMap

    /// The lines of a page, by their place among all; empty for one with none.
    private func lines(on page: Int) -> [Int] {
        starts.indices.filter { pages.page(of: starts[$0]) == page }
    }

    func count(on page: Int) -> Int { lines(on: page).count }

    /// The line that has `tick`, the first for one before it; nil with no lines.
    func line(holding tick: Double) -> Line? {
        guard let line = starts.lastIndex(where: { $0 <= tick }) ?? starts.indices.first else { return nil }
        let page = pages.page(of: starts[line])
        return lines(on: page).firstIndex(of: line).map { Line(page: page, number: $0) }
    }

    /// The middle of a line in the notes: of a bar torn over two lines, its beginning is on the line of the notes before.
    func middle(of line: Line) -> Double? {
        let lines = lines(on: line.page)
        guard lines.indices.contains(line.number) else { return nil }
        let index = lines[line.number]
        return index + 1 < starts.count ? (starts[index] + starts[index + 1]) / 2 : starts[index]
    }
}
