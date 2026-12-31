import SwiftUI

/// How a mark over the picture of the whole piece is drawn where the notes leave it room: a bracket over a line or under it, which goes round
/// the numbers printed there (#1361), and a name on it on the page's own paper.
struct PolkaWholePen {
    let bars: PolkaWholeBars
    /// The numbers printed over the bars.
    let numbers: [CGRect]

    /// Where the bracket over a run stands.
    func bracket(over run: PolkaWholeBars.Run) -> CGRect { bracket(run, at: run.above - PolkaSpace.md) }

    /// Where the one under it stands, its ends turned up to the notes.
    func bracket(under run: PolkaWholeBars.Run) -> CGRect { bracket(run, at: under(run) - PolkaSpace.xs) }

    private func bracket(_ run: PolkaWholeBars.Run, at y: CGFloat) -> CGRect {
        CGRect(x: run.frame.minX + PolkaSpace.xxs, y: y, width: max(run.frame.width - PolkaSpace.xs, 0), height: PolkaSpace.xs)
    }

    /// Under the notes of a run: where the dots of the work go, and a bracket under them.
    func under(_ run: PolkaWholeBars.Run) -> CGFloat { max(run.below, run.frame.maxY + PolkaSpace.xs) + PolkaSpace.xs }

    private func printed(at frame: CGRect) -> [CGRect] {
        numbers.filter { $0.minY < frame.minY + PolkaSpace.sm && $0.maxY > frame.minY - PolkaSpace.sm }
    }

    /// The bracket's line, which leaves the numbers whole.
    func draw(_ bracket: PolkaWholeBracket, in frame: CGRect, with colour: Color, style: StrokeStyle, on context: inout GraphicsContext) {
        let there = printed(at: frame)
        var line = context
        if !there.isEmpty { line.clip(to: Path { path in there.forEach { path.addRect($0.insetBy(dx: -PolkaSpace.xs, dy: -PolkaSpace.xs)) } }, options: .inverse) }
        line.stroke(bracket.path(in: frame), with: .color(colour), style: style)
    }

    /// Where on the bracket a name has its room.
    func room(on frame: CGRect) -> ClosedRange<CGFloat> {
        PolkaWholeMarks.room(on: frame, past: printed(at: frame), gap: PolkaSpace.xs, least: PolkaSpace.xxxl * 2)
    }

    /// The first of a section's lines with room for a name `width` wide on its bracket, else the one with the most, and that room.
    func named(_ frames: [CGRect], width: CGFloat) -> (line: Int, room: ClosedRange<CGFloat>)? {
        let rooms = frames.map(room)
        func wide(_ room: ClosedRange<CGFloat>) -> CGFloat { room.upperBound - room.lowerBound }
        guard let line = rooms.firstIndex(where: { wide($0) - PolkaSpace.lg >= width }) ?? rooms.indices.max(by: { wide(rooms[$0]) < wide(rooms[$1]) }) else { return nil }
        return (line, rooms[line])
    }

    /// A name on its mark, on the page's own paper: two lines stand too near for it to go beside the mark. One longer than its `room` ends in «…».
    func write(_ name: String, at start: CGPoint, room: CGFloat, in context: inout GraphicsContext) {
        let words = context.resolve(Self.hand(name))
        let size = words.measure(in: Self.endless)
        let width = max(min(size.width, room), 0)
        clear(CGRect(x: start.x - PolkaSpace.xs, y: start.y - PolkaSpace.sm, width: width + PolkaSpace.sm, height: PolkaSpace.lg), in: &context)
        context.draw(words, in: CGRect(x: start.x, y: start.y - size.height / 2, width: width, height: size.height))
    }

    /// The musician's section: its bracket, line by line, and its name on it.
    func section(_ ticks: Range<Double>, named name: String?, chosen: Bool, in context: inout GraphicsContext) {
        let runs = bars.runs(of: ticks)
        let style = StrokeStyle(lineWidth: chosen ? PolkaMeasure.wholeSectionLineChosen : PolkaMeasure.wholeSectionLine, lineCap: .round, lineJoin: .round)
        for run in runs {
            draw(PolkaWholeBracket(opens: run.opens, closes: run.closes), in: bracket(over: run), with: PolkaColor.pencil, style: style, on: &context)
        }
        guard let name, let place = named(runs.map(bracket(over:)), width: Self.width(of: name, in: context)) else { return }
        write(name, at: CGPoint(x: place.room.lowerBound + PolkaSpace.sm, y: bracket(over: runs[place.line]).minY),
              room: place.room.upperBound - place.room.lowerBound - PolkaSpace.lg, in: &context)
    }

    /// A section of the app's version, dashed, over the notes or `under` them, its letter on a plate.
    func guess(_ section: SectionGuessAnswer.Section, under: Bool, in context: inout GraphicsContext) {
        let runs = bars.runs(of: section.ticks)
        let frames = runs.map { under ? bracket(under: $0) : bracket(over: $0) }
        let style = StrokeStyle(lineWidth: PolkaMeasure.wholeGuessLine, lineJoin: .round, dash: PolkaSize.guessDash)
        for (run, frame) in zip(runs, frames) {
            draw(PolkaWholeBracket(opens: run.opens, closes: run.closes, under: under), in: frame, with: PolkaColor.app, style: style, on: &context)
        }
        let letter = context.resolve(Text(section.letter).font(PolkaType.appLabel.fixedFont).foregroundStyle(PolkaColor.app))
        let size = letter.measure(in: Self.endless)
        let height = PolkaMeasure.wholeGuessPlate, width = max(size.width + PolkaSpace.md, height)
        guard let place = named(frames, width: width) else { return }
        let line = under ? frames[place.line].maxY : frames[place.line].minY
        let plate = CGRect(x: place.room.lowerBound + PolkaSpace.sm, y: line - height / 2, width: width, height: height)
        clear(plate.insetBy(dx: -PolkaSpace.xxs, dy: 0), in: &context)
        context.stroke(Path(roundedRect: plate, cornerRadius: PolkaRadius.xs), with: .color(PolkaColor.app),
                       style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, dash: PolkaSize.guessDash.map { $0 / 2 }))
        context.draw(letter, at: CGPoint(x: plate.midX, y: plate.midY))
    }

    /// The page's own paper under what stands on a line.
    func clear(_ frame: CGRect, in context: inout GraphicsContext) { context.fill(Path(frame), with: .color(PolkaColor.page)) }

    static func width(of name: String, in context: GraphicsContext) -> CGFloat { context.resolve(hand(name)).measure(in: endless).width }

    private static let endless = CGSize(width: CGFloat.infinity, height: CGFloat.infinity)

    /// A name in the musician's hand, at the size of the names in the notes whatever the system's text size.
    private static func hand(_ name: String) -> Text {
        Text(name).font(PolkaType.handMark.sized(PolkaMeasure.phraseName).fixedFont).foregroundStyle(PolkaColor.pencil)
    }
}

/// A bracket over a phrase or a section: a line with its ends turned down, those of them that are there; `under` the notes they are turned up.
struct PolkaWholeBracket: Shape {
    var opens = true
    var closes = true
    var under = false

    static let line = StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: .round, lineJoin: .round)

    func path(in rect: CGRect) -> Path {
        let (line, end) = under ? (rect.maxY, rect.minY) : (rect.minY, rect.maxY)
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: opens ? end : line))
        path.addLine(to: CGPoint(x: rect.minX, y: line))
        path.addLine(to: CGPoint(x: rect.maxX, y: line))
        if closes { path.addLine(to: CGPoint(x: rect.maxX, y: end)) }
        return path
    }
}
