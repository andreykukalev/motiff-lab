import SwiftUI

/// What the piece's strip draws of the piece (PolkaPieceStripLine), as things stand when it is drawn, thin or open: the phrases, a line or
/// cells (canvas PS-01…PS-03, IN-19), and the marks, which stand over the pages too (`marks`; canvas IN-20, IN-20b).
struct PolkaPieceTrack {
    /// Where the piece ends, in ticks, more than 0.
    let end: Double
    let units: [PhraseUnit]
    let place: Range<Double>?
    /// The place the shelf's way back leads to (PolkaWayBack).
    let back: Range<Double>?
    let inView: Range<Double>?
    let cursor: Double
    let doubts: PolkaStripDoubts
    /// The phrase under the finger on the open track, by its number.
    var touched: Int?

    func x(_ tick: Double, _ width: CGFloat) -> CGFloat {
        CGFloat(min(max(tick / end, 0), 1)) * width
    }

    /// The stretch across the track, `high` about the line at `y`, never narrower than it is high or than a mark.
    private func band(_ stretch: Range<Double>, y: CGFloat, high: CGFloat, width: CGFloat) -> CGRect {
        let left = x(stretch.lowerBound, width)
        return CGRect(x: left, y: y - high / 2, width: max(x(stretch.upperBound, width) - left, PolkaMeasure.stripPlaceLine), height: high)
    }

    /// How far over the foot of a track the thin line stands, the numbers over it (PS-01).
    static let foot = PolkaSpace.sm + PolkaSpace.xxs

    /// Where the line goes: open, through the cells' middle (PS-03).
    static func line(_ size: CGSize, open: Bool) -> CGFloat { open ? size.height / 2 : size.height - foot }

    /// The track by the phrases.
    func draw(in context: inout GraphicsContext, size: CGSize, open: Bool) {
        let width = size.width
        let y = Self.line(size, open: open)
        let mark = PolkaMeasure.stripMark
        var line = Path()
        line.move(to: CGPoint(x: 0, y: y))
        line.addLine(to: CGPoint(x: width, y: y))
        line.move(to: CGPoint(x: width, y: y - mark / 2))
        line.addLine(to: CGPoint(x: width, y: y + mark / 2))
        context.stroke(line, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        if open { cells(y: y, width: width, in: &context) } else { phrases(y: y, width: width, in: &context) }
        marks(in: &context, size: size, open: open)
    }

    /// What is in doubt, and the cursor, over the phrases or the pages.
    func marks(in context: inout GraphicsContext, size: CGSize, open: Bool) {
        let y = Self.line(size, open: open)
        // Open, the rings stand on the cells' upper edge, clear of the numbers in them.
        marks(y: y, ringsAt: y - (open ? PolkaMeasure.stripCell / 2 : PolkaPdfMeasure.doubtStripAbove),
              reach: open ? size.height / 2 - PolkaSpace.xxs : PolkaMeasure.stripMark / 2, width: size.width, in: &context)
    }

    /// The phrases as pencil lines with their numbers, the place left as an empty frame (canvas NE-07), the place and the stretch in view.
    private func phrases(y: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        for unit in units {
            let span = band(Self.ticks(unit), y: y, high: PolkaMeasure.stripPhraseLine, width: width)
            stroke(span, PolkaColor.pencil, in: &context)
            divisions(unit, y: y, high: PolkaMeasure.stripMark, width: width, in: &context)
            context.draw(number(unit.number, PolkaMeasure.stripNumber), at: CGPoint(x: span.midX, y: y - PolkaSpace.xs), anchor: .bottom)
        }
        if let back {
            let frame = Path(roundedRect: band(back, y: y, high: PolkaSize.backFrame, width: width), cornerRadius: PolkaSize.backFrame / 2)
            context.fill(frame, with: .color(PolkaColor.paper))
            context.stroke(frame, with: .color(PolkaColor.edge), lineWidth: PolkaMeasure.placeEdge)
        }
        if let place { stroke(band(place, y: y, high: PolkaMeasure.stripPlaceLine, width: width), PolkaColor.edge, in: &context) }
        if let inView {
            let window = band(inView, y: y, high: PolkaMeasure.stripPlaceLine, width: width)
            context.fill(Path(roundedRect: window, cornerRadius: window.height / 2), with: .color(PolkaColor.viewportFill))
        }
    }

    /// The open track's window on the stretch in view and its cells.
    private func cells(y: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        if let inView {
            let window = Path(roundedRect: band(inView, y: y, high: PolkaMeasure.stripCell + PolkaSpace.sm, width: width), cornerRadius: PolkaRadius.xs)
            context.fill(window, with: .color(PolkaColor.viewportFill))
            context.stroke(window, with: .color(PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        }
        for unit in units {
            let phrase = Self.ticks(unit)
            let look: Cell = phrase == place || unit.number == touched ? .chosen : phrase.contains(cursor) ? .cursor : .plain
            cell(phrase, number: unit.number, look: look, y: y, width: width, in: &context)
            divisions(unit, y: y, high: PolkaMeasure.stripCell, width: width, in: &context)
        }
        if let place, !units.contains(where: { Self.ticks($0) == place }) { cell(place, number: nil, look: .chosen, y: y, width: width, in: &context) }
    }

    /// What is in doubt and the cursor, whole at the piece's ends too, where half of it would fall off the track.
    private func marks(y: CGFloat, ringsAt: CGFloat, reach: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        doubts.draw(in: &context, line: y, ringsAt: ringsAt, width: width) { x($0, width) }
        let half = PolkaMeasure.soundLine / 2
        let at = min(max(x(cursor, width), half), width - half)
        var line = Path()
        line.move(to: CGPoint(x: at, y: y - reach))
        line.addLine(to: CGPoint(x: at, y: y + reach))
        context.stroke(line, with: .color(PolkaColor.playhead), style: StrokeStyle(lineWidth: PolkaMeasure.soundLine, lineCap: .round))
    }

    private static func ticks(_ unit: PhraseUnit) -> Range<Double> { unit.selectableOnset..<unit.selectableEnd }

    /// A stretch of the thin strip as a line with round ends, as thick as `span` is high, inside its ends.
    private func stroke(_ span: CGRect, _ colour: Color, in context: inout GraphicsContext) {
        var line = Path()
        line.move(to: CGPoint(x: span.minX + span.height / 2, y: span.midY))
        line.addLine(to: CGPoint(x: max(span.maxX - span.height / 2, span.minX + span.height / 2), y: span.midY))
        context.stroke(line, with: .color(colour), style: StrokeStyle(lineWidth: span.height, lineCap: .round))
    }

    /// How a cell of the open strip looks: a phrase's, the one with the cursor (outlined in pencil, kit «Знак своей
    /// фразы»), or the place's and the one under the finger (lit as the place is in the notes).
    private enum Cell { case plain, cursor, chosen }

    /// A phrase's cell in the open strip (`strip-cell` high, on `paper` in a pencil frame, its number by hand), or the
    /// place's: `band` in an `edge` frame.
    private func cell(_ stretch: Range<Double>, number: Int?, look: Cell, y: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        let frame = band(stretch, y: y, high: PolkaMeasure.stripCell, width: width).insetBy(dx: PolkaSpace.xxs / 2, dy: 0)
        let shape = Path(roundedRect: frame, cornerRadius: PolkaRadius.xs)
        if number != nil { context.fill(shape, with: .color(PolkaColor.paper)) }
        if look == .chosen { context.fill(shape, with: .color(PolkaColor.band)) }
        let line = look == .chosen ? PolkaMeasure.stripCellChosen : look == .cursor ? PolkaMeasure.stripCellCursor : PolkaMeasure.controlBorderWidth
        context.stroke(shape, with: .color(look == .chosen ? PolkaColor.edge : PolkaColor.pencil), lineWidth: line)
        if let number { context.draw(self.number(number, PolkaMeasure.stripCellNumber), at: CGPoint(x: frame.midX, y: frame.midY)) }
    }

    /// A phrase's parts as thin pencil divisions inside its stretch (kit «Части фразы»), `high` about the line at `y`.
    private func divisions(_ unit: PhraseUnit, y: CGFloat, high: CGFloat, width: CGFloat, in context: inout GraphicsContext) {
        var lines = Path()
        for part in unit.parts.dropFirst() {
            lines.move(to: CGPoint(x: x(part.onset, width), y: y - high / 2))
            lines.addLine(to: CGPoint(x: x(part.onset, width), y: y + high / 2))
        }
        context.stroke(lines, with: .color(PolkaColor.pencil), lineWidth: PolkaMeasure.stripPartLine)
    }

    /// A phrase's number in the musician's hand, at the size the strip draws it whatever the system's text size.
    private func number(_ number: Int, _ size: CGFloat) -> Text {
        Text(String(number)).font(PolkaType.handMark.sized(size).fixedFont).foregroundStyle(PolkaColor.pencil)
    }
}
