import SwiftUI

/// What is drawn of a piece on its map and never moves under the finger (kit rules, «Карта пьесы»; canvas NT-07, NT-08, IN-20, PS-09), of
/// notes and of a PDF: brackets with a number at the start of each (the musician's own phrases in pencil by hand, or the pages), the thin
/// divisions of a phrase's parts, the piece's line to its end with the place and the frame of the place left on it, and the bookmarks'
/// flags; grown, the phrases' names and the numbers of bars too, where they have room. Equal while all of it is, so it is drawn once.
struct PolkaMapPicture: View, Equatable {
    struct Section: Equatable {
        let number: Int
        var name = ""
        let span: Range<Double>
        /// Where its parts divide it.
        var parts: [Double] = []
    }

    struct Bar: Equatable {
        let number: Int
        let at: Double
    }

    struct What: Equatable {
        var sections: [Section] = []
        /// The sections are the musician's phrases, else pages.
        var hand = false
        /// Laid over another picture, a recording's wave: no line of the piece, and numbers only on the grown map.
        var over = false
        /// Between a bracket's end and its section's.
        var inset = PolkaMapMeasure.phraseInset
        var place: Range<Double>?
        /// The place left, where the shelf's button goes back to.
        var left: Range<Double>?
        var flags: [Double] = []
        /// Where tries stand in the piece in the place of what is written.
        var tries: [Range<Double>] = []
        /// The bars numbered under the line, the first to have room first.
        var bars: [Bar] = []
        /// No page can be shown: the file is not on this iPad.
        var pale = false
    }

    let track: PolkaMapTrack
    let grown: Bool
    let what: What

    var body: some View {
        Canvas { context, _ in draw(in: &context) }
    }

    /// The numbers of `count` sections that can stand `step` apart: each, or with too little room the first, the last and the round ones,
    /// every tenth, twentieth, fortieth…, as many as keep a touch target's width between them (E-pdf-13).
    nonisolated static func numbered(count: Int, step: CGFloat) -> Set<Int> {
        guard count > 0 else { return [] }
        guard step < PolkaMapMeasure.restNumberHand + PolkaMapMeasure.restNumberGap else { return Set(1...count) }
        var every = PolkaMapMeasure.barEvery
        while every < count, CGFloat(every) * step < PolkaSize.touchMin { every *= 2 }
        let room = Int((PolkaSize.touchMin / max(step, .ulpOfOne)).rounded(.up))
        return Set([1, count] + stride(from: every, to: count, by: every).filter { $0 - 1 >= room && count - $0 >= room })
    }

    private func draw(in context: inout GraphicsContext) {
        let line = grown ? PolkaMapMeasure.lineY : PolkaMapMeasure.restLineY
        let tick = PolkaMapMeasure.lineTick
        let piece = what.over ? Path() : Path { path in
            path.move(to: CGPoint(x: track.from, y: line))
            path.addLine(to: CGPoint(x: track.end, y: line))
            path.move(to: CGPoint(x: track.end, y: line - tick))
            path.addLine(to: CGPoint(x: track.end, y: line + tick))
        }
        context.stroke(piece, with: .color(what.pale ? PolkaColor.line : PolkaColor.controlBorder), lineWidth: PolkaMeasure.controlBorderWidth)
        for tried in what.tries { self.tried(tried, line: line, in: &context) }
        let starts = sections(in: &context)
        flags(beside: starts, in: &context)
        if let left = what.left { self.left(left, line: line, in: &context) }
        if let place = what.place { self.place(place, line: line, in: &context) }
        if grown { bars(in: &context) }
    }

    // MARK: - The sections

    private var ink: Color { what.pale ? PolkaColor.nodata : what.hand ? PolkaColor.pencil : PolkaColor.textMuted }

    /// The brackets with their numbers and names; answers where the numbers' words stand, for the flags beside them.
    private func sections(in context: inout GraphicsContext) -> [ClosedRange<CGFloat>] {
        let y = grown ? PolkaMapMeasure.bracketY : PolkaMapMeasure.restBracketY
        let depth = grown ? PolkaMapMeasure.bracketDepth : PolkaMapMeasure.restBracketDepth
        let numbered = Self.numbered(count: what.sections.count, step: track.width / CGFloat(max(what.sections.count, 1)))
        var brackets = Path(), parts = Path()
        var words: [ClosedRange<CGFloat>] = []
        for section in what.sections {
            let (left, right) = ends(section)
            brackets.move(to: CGPoint(x: left, y: y))
            brackets.addLine(to: CGPoint(x: left, y: y - depth))
            brackets.addLine(to: CGPoint(x: right, y: y - depth))
            brackets.addLine(to: CGPoint(x: right, y: y))
            for part in section.parts {
                parts.move(to: CGPoint(x: track.x(part), y: y - depth))
                parts.addLine(to: CGPoint(x: track.x(part), y: y + depth))
            }
            let from = left + (grown ? PolkaMapMeasure.numberGap : PolkaMapMeasure.restNumberGap)
            // A number that would stand on the one before is left out.
            if grown || !what.over, numbered.contains(section.number), from > (words.last?.upperBound ?? -.infinity) + PolkaSpace.xxs {
                words.append(from...title(section, from: from, to: right, in: &context))
            }
        }
        let width = grown ? PolkaMapMeasure.bracketLine : PolkaMapMeasure.restBracketLine
        context.stroke(brackets, with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        context.stroke(parts, with: .color(ink), lineWidth: PolkaMapMeasure.partLine)
        return words
    }

    /// A bracket's ends, its inset less where the section has no room for it.
    private func ends(_ section: Section) -> (CGFloat, CGFloat) {
        let (left, right) = (track.x(section.span.lowerBound), track.x(section.span.upperBound))
        let inset = min(what.inset, max(right - left - 1, 0) / 2)
        return (left + inset, right - inset)
    }

    /// A section's number, and its name after it where the map has grown and the bracket has room; answers where they end.
    private func title(_ section: Section, from: CGFloat, to: CGFloat, in context: inout GraphicsContext) -> CGFloat {
        let base = grown ? PolkaMapMeasure.numberBase : PolkaMapMeasure.restNumberBase
        let number = String(section.number)
        if grown, !section.name.isEmpty {
            let named = context.resolve(text(number + " · " + section.name))
            if from + named.measure(in: Self.anySize).width <= to { return write(named, x: from, base: base, in: &context) }
        }
        return write(context.resolve(text(number)), x: from, base: base, in: &context)
    }

    private func text(_ words: String) -> Text {
        let style = what.hand
            ? PolkaType.handMark.sized(grown ? PolkaMapMeasure.numberHand : PolkaMapMeasure.restNumberHand)
            : PolkaType.shelfLabel.sized(grown ? PolkaMapMeasure.numberPage : PolkaMapMeasure.restNumberPage)
        return Text(words).font(style.fixedFont).foregroundStyle(ink)
    }

    // MARK: - The line

    /// Where a try stands (canvas B-39, B-40): a tint from the brackets to the line, and a dot by its end.
    private func tried(_ place: Range<Double>, line y: CGFloat, in context: inout GraphicsContext) {
        let top = grown ? PolkaMapMeasure.bracketY - PolkaMapMeasure.bracketDepth : PolkaMapMeasure.restBracketY - PolkaMapMeasure.restBracketDepth
        let dot = 2 * PolkaMapMeasure.tryDot, from = track.x(place.lowerBound), to = max(track.x(place.upperBound), from + dot)
        context.fill(Path(roundedRect: CGRect(x: from, y: top, width: to - from, height: y - top), cornerRadius: PolkaMapMeasure.tryRadius), with: .color(PolkaColor.trialTint))
        context.fill(Path(ellipseIn: CGRect(x: to - dot, y: (top + y - dot) / 2, width: dot, height: dot)), with: .color(PolkaColor.trial))
    }

    /// The bookmarks at their places' starts, after a number that stands there.
    private func flags(beside words: [ClosedRange<CGFloat>], in context: inout GraphicsContext) {
        guard !what.flags.isEmpty else { return }
        let side = grown ? PolkaMapMeasure.flag : PolkaMapMeasure.restFlag
        let base = grown ? PolkaMapMeasure.numberBase : PolkaMapMeasure.restNumberBase
        var flag = context.resolve(Image(PolkaSignName.bookmarkOn.assetName))
        flag.shading = .color(PolkaColor.pencil)
        for at in what.flags {
            var x = min(track.x(at), track.end - side)
            if let word = words.first(where: { $0.lowerBound < x + side && x < $0.upperBound }) { x = word.upperBound + PolkaSpace.xxs }
            context.draw(flag, in: CGRect(x: x, y: base - side, width: side, height: side))
        }
    }

    /// An empty frame round the place left (kit rules, «Кнопка возврата (NE-06)»), no narrower than it is high.
    private func left(_ place: Range<Double>, line y: CGFloat, in context: inout GraphicsContext) {
        let from = track.x(place.lowerBound), height = PolkaSize.backFrame, line = PolkaMapMeasure.leftLine
        let frame = CGRect(x: from, y: y - height / 2, width: max(track.x(place.upperBound) - from, height), height: height)
        context.stroke(Path(roundedRect: frame.insetBy(dx: line / 2, dy: line / 2), cornerRadius: PolkaMapMeasure.leftRadius - line / 2),
                       with: .color(PolkaColor.edge), lineWidth: line)
    }

    private func place(_ place: Range<Double>, line y: CGFloat, in context: inout GraphicsContext) {
        let width = grown ? PolkaMapMeasure.place : PolkaMapMeasure.restPlace
        let from = track.x(place.lowerBound) + width / 2
        let path = Path { path in
            path.move(to: CGPoint(x: from, y: y))
            path.addLine(to: CGPoint(x: max(track.x(place.upperBound) - width / 2, from), y: y))
        }
        context.stroke(path, with: .color(PolkaColor.edge), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    /// The bars' numbers under the line, each only where it stands on none before it.
    private func bars(in context: inout GraphicsContext) {
        var taken: [ClosedRange<CGFloat>] = []
        for bar in what.bars {
            let words = context.resolve(Text(String(bar.number)).font(PolkaType.pageNumber.sized(PolkaMapMeasure.barNumber).fixedFont)
                .foregroundStyle(PolkaColor.textMuted))
            let x = track.x(bar.at), width = words.measure(in: Self.anySize).width
            let room = (x - PolkaSpace.sm)...(x + width + PolkaSpace.sm)
            guard x + width <= track.end, !taken.contains(where: { $0.overlaps(room) }) else { continue }
            taken.append(x...write(words, x: x, base: PolkaMapMeasure.barBase, in: &context))
        }
    }

    private static let anySize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)

    /// Words from `x` on the baseline `base`; answers where they end.
    private func write(_ words: GraphicsContext.ResolvedText, x: CGFloat, base: CGFloat, in context: inout GraphicsContext) -> CGFloat {
        context.draw(words, at: CGPoint(x: x, y: base - words.firstBaseline(in: Self.anySize)), anchor: .topLeading)
        return x + words.measure(in: Self.anySize).width
    }
}
