import SwiftUI

/// How the pages are drawn on the line over the shelf, a PDF's (PolkaPdfStrip) and the notes' in «Стр.» (PolkaPieceStripLine): thin, lines with
/// numbers, those in view in `ink` (canvas PS-09, IN-20); open, a cell for each (canvas IN-20b).
enum PolkaPagesLine {
    /// The line at `y` with its numbers, pale where no page can be shown.
    static func draw(_ map: PolkaPagesLineMap, y: CGFloat, in context: inout GraphicsContext) {
        let rest = map.shown == nil ? PolkaColor.line : PolkaColor.controlBorder
        let numbers = map.shown == nil ? PolkaColor.nodata : PolkaColor.textMuted
        if map.ruled {
            rule(map, y: y, rest, in: &context)
        } else {
            for page in 1...map.count where map.shown?.contains(page) != true { line(map.line(page), y: y, rest, PolkaMeasure.stripPageLine, in: &context) }
            if let shown = map.shown { for page in shown { line(map.line(page), y: y, PolkaColor.ink, PolkaMeasure.stripPageShown, in: &context) } }
        }
        for mark in map.marks {
            let words = Text(mark.words).font((mark.inView ? PolkaType.labelSm.bolder : PolkaType.pageNumber).fixedFont)
                .foregroundStyle(mark.inView ? PolkaColor.ink : numbers)
            context.draw(words, at: CGPoint(x: mark.x, y: y - PolkaSpace.xs), anchor: .bottom)
        }
    }

    /// The open line's cells about `y`, the pages in view framed in `ink`.
    static func cells(_ map: PolkaPagesLineMap, y: CGFloat, in context: inout GraphicsContext) {
        for page in 1...map.count {
            let shown = map.shown?.contains(page) == true
            let line = map.line(page)
            let frame = CGRect(x: line.lowerBound, y: y - PolkaMeasure.stripCell / 2, width: line.upperBound - line.lowerBound,
                               height: PolkaMeasure.stripCell)
            let shape = Path(roundedRect: frame.insetBy(dx: PolkaSpace.xxs / 2, dy: 0), cornerRadius: PolkaRadius.xs)
            context.fill(shape, with: .color(shown ? PolkaColor.surface2 : PolkaColor.paper))
            context.stroke(shape, with: .color(shown ? PolkaColor.ink : PolkaColor.controlBorder),
                           lineWidth: shown ? PolkaMeasure.stripCellChosen : PolkaMeasure.controlBorderWidth)
        }
        for mark in map.marks {
            let style = (mark.inView ? PolkaType.labelSm.bolder : PolkaType.sliderScale).sized(PolkaMeasure.stripPageCellNumber)
            context.draw(Text(mark.words).font(style.fixedFont).foregroundStyle(PolkaColor.ink), at: CGPoint(x: mark.x, y: y))
        }
    }

    /// The line with a tick where each page starts, the round pages' longer, and the pages in view over it.
    private static func rule(_ map: PolkaPagesLineMap, y: CGFloat, _ rest: Color, in context: inout GraphicsContext) {
        var path = Path()
        path.move(to: CGPoint(x: map.line(1).lowerBound, y: y))
        path.addLine(to: CGPoint(x: map.line(map.count).upperBound, y: y))
        func tick(_ page: Int, _ high: CGFloat) {
            let x = map.line(page).lowerBound
            path.move(to: CGPoint(x: x, y: y - high / 2))
            path.addLine(to: CGPoint(x: x, y: y + high / 2))
        }
        if map.ticksEach { for page in 1...map.count { tick(page, PolkaMeasure.stripPageTick) } }
        for page in map.round { tick(page, PolkaMeasure.stripPageTickRound) }
        context.stroke(path, with: .color(rest), lineWidth: PolkaMeasure.controlBorderWidth)
        guard let shown = map.shown else { return }
        line(map.line(shown.lowerBound).lowerBound...map.line(shown.upperBound).upperBound, y: y, PolkaColor.ink, PolkaMeasure.stripPageShown, in: &context)
    }

    private static func line(_ line: ClosedRange<CGFloat>, y: CGFloat, _ colour: Color, _ width: CGFloat, in context: inout GraphicsContext) {
        let path = Path { path in
            path.move(to: CGPoint(x: line.lowerBound, y: y))
            path.addLine(to: CGPoint(x: line.upperBound, y: y))
        }
        context.stroke(path, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
