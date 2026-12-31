import SwiftUI

/// What the musician has in the piece, as the whole piece shows it: their own phrases, the chosen place, the stretches
/// they worked at, the places they named, the bars they coloured, the line «Сыграть сразу» took, and the stretch whose notes are hidden, which the picture leaves out too (PolkaWholePicture).
struct PolkaWholeMarks: Equatable {
    var phrases: [PhraseUnit] = []
    var place: Range<Double>?
    /// The place a tool took by itself (`SelectionModel.taken`).
    var taken: Range<Double>?
    var worked: [Range<Double>] = []
    /// The places named that are no own phrase.
    var named: [PlaceNameSign] = []
    var coloured: [HighlightMark] = []
    var hidden: Range<Double>?

    /// A mark the legend explains; only those that are in the piece.
    enum Kind: String, CaseIterable, Identifiable {
        case phrases, place, worked, named, coloured

        var id: String { rawValue }
    }

    var kinds: [Kind] {
        Kind.allCases.filter { kind in
            switch kind {
            case .phrases: !phrases.isEmpty
            case .place: place != nil
            case .worked: !worked.isEmpty
            case .named: !named.isEmpty
            case .coloured: !coloured.isEmpty
            }
        }
    }

    /// What VoiceOver says of the bar `ticks`: the phrase and the named places that start in it, that it is in the place, that the musician
    /// worked there and coloured it, that its notes are hidden.
    func words(of ticks: Range<Double>, beats: BarBeats, _ text: UIText) -> String {
        let starts = phrases.filter { ticks.contains($0.onset) }.map { PhrasePlace(unit: $0).spoken(in: beats, text) }
            + named.filter { ticks.contains($0.place.lowerBound) }.map(\.spoken)
        let said: [String?] = [place.flatMap { $0.overlaps(ticks) ? text["polkaPiece.whole.place"] : nil },
                               worked.contains { $0.overlaps(ticks) } ? text["polkaPiece.whole.worked"] : nil,
                               coloured.contains { ($0.onset..<$0.end).overlaps(ticks) } ? text["polkaPiece.whole.coloured"] : nil,
                               hidden.flatMap { $0.overlaps(ticks) ? text["closed.label"] : nil }]
        return (starts + said.compactMap { $0 }).joined(separator: ", ")
    }

    /// The phrase's name over its bracket where it has room there, else its number; nil where even that has none.
    static func name(of phrase: PhraseUnit, room: CGFloat, width: (String) -> CGFloat) -> String? {
        [phrase.name, String(phrase.number)].first { !$0.isEmpty && width($0) <= room }
    }

    /// Where a name on the bracket `frame` has its room (E-whole-15): the first stretch between the numbers printed there, a bar's or an ending's,
    /// that is `least` wide, else the widest, `gap` from them.
    static func room(on frame: CGRect, past numbers: [CGRect], gap: CGFloat, least: CGFloat) -> ClosedRange<CGFloat> {
        var free: [ClosedRange<CGFloat>] = []
        var start = frame.minX
        for number in numbers.sorted(by: { $0.minX < $1.minX }) where number.maxX > start && number.minX < frame.maxX {
            if number.minX - gap > start { free.append(start...(number.minX - gap)) }
            start = number.maxX + gap
        }
        free.append(start...max(start, frame.maxX))
        func width(_ range: ClosedRange<CGFloat>) -> CGFloat { range.upperBound - range.lowerBound }
        return free.first { width($0) >= least } ?? free.max { width($0) < width($1) } ?? start...start
    }
}

/// The marks over the picture of the whole piece (canvas B-07): a phrase as a pencil bracket over its lines with its name
/// by hand on it where it starts, going round the numbers printed there (#1361), the place as `band` in its corners, the line a tool took in a
/// dashed frame, a dotted line under the bars worked at with the name of a named place on it, and the musician's colours. Drawn
/// over the notes: no mark engraves them again.
struct PolkaWholeMarksView: View {
    let marks: PolkaWholeMarks
    let bars: PolkaWholeBars
    /// The numbers printed over the bars.
    let numbers: [CGRect]

    var body: some View {
        Canvas { context, _ in
            for mark in marks.coloured { colour(mark, in: &context) }
            if let place = marks.place { band(place, in: &context) }
            if let taken = marks.taken { frame(taken, in: &context) }
            for worked in marks.worked { dots(worked, in: &context) }
            for place in marks.named { name(place, in: &context) }
            for phrase in marks.phrases { bracket(phrase, in: &context) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func band(_ ticks: Range<Double>, in context: inout GraphicsContext) {
        for run in bars.runs(of: ticks) {
            let frame = run.frame.insetBy(dx: 0, dy: -PolkaSpace.xs)
            context.fill(Path(frame), with: .color(PolkaColor.band))
            context.stroke(PolkaWaveBrackets(opens: run.opens, closes: run.closes).path(in: frame), with: .color(PolkaColor.edge),
                           style: StrokeStyle(lineWidth: PolkaMeasure.placeEdge, lineCap: .round, lineJoin: .round))
        }
    }

    private func colour(_ mark: HighlightMark, in context: inout GraphicsContext) {
        guard let paint = HighlightInk(kept: mark.colour)?.paint else { return }
        for run in bars.runs(of: mark.onset..<mark.end) {
            context.fill(Path(run.frame.insetBy(dx: 0, dy: -PolkaSpace.xs)), with: .color(Color(polka: paint)))
        }
    }

    /// The line taken and not chosen, as its swatch is (`PolkaPlaceSwatch.offered`).
    private func frame(_ ticks: Range<Double>, in context: inout GraphicsContext) {
        for run in bars.runs(of: ticks) {
            let around = CGRect(x: run.frame.minX, y: run.above, width: run.frame.width, height: run.below - run.above).insetBy(dx: 0, dy: -PolkaSpace.xs)
            context.stroke(Path(roundedRect: around, cornerRadius: PolkaRadius.xs), with: .color(PolkaColor.textMuted),
                           style: StrokeStyle(lineWidth: PolkaMeasure.placeEdge, dash: [PolkaMeasure.placeOfferDashGap, PolkaMeasure.placeOfferDashGap]))
        }
    }

    /// Under the notes on the first line of a run: where the dots of the work go.
    private func under(_ run: PolkaWholeBars.Run) -> CGFloat { max(run.below, run.frame.maxY + PolkaSpace.xs) + PolkaSpace.xs }

    private func name(_ named: PlaceNameSign, in context: inout GraphicsContext) {
        guard let run = bars.runs(of: named.place).first,
              let line = bars.lines.first(where: { $0.contains(CGPoint(x: run.frame.midX, y: run.frame.midY)) }) else { return }
        write(named.name, at: CGPoint(x: run.frame.minX + PolkaSpace.xs, y: under(run)), room: line.maxX - run.frame.minX - PolkaSpace.xs, in: &context)
    }

    private func dots(_ ticks: Range<Double>, in context: inout GraphicsContext) {
        for run in bars.runs(of: ticks) {
            let y = under(run)
            var line = Path()
            line.move(to: CGPoint(x: run.frame.minX, y: y))
            line.addLine(to: CGPoint(x: run.frame.maxX, y: y))
            context.stroke(line, with: .color(PolkaColor.textMuted), style: Self.dotted)
        }
    }

    private func bracket(_ phrase: PhraseUnit, in context: inout GraphicsContext) {
        for run in bars.runs(of: phrase.onset..<phrase.end) {
            let y = run.above - PolkaSpace.md
            let frame = CGRect(x: run.frame.minX + PolkaSpace.xxs, y: y, width: max(run.frame.width - PolkaSpace.xs, 0), height: PolkaSpace.xs)
            let there = numbers.filter { $0.minY < y + PolkaSpace.sm && $0.maxY > y - PolkaSpace.sm }
            var line = context
            // The numbers are read whole: the bracket goes round them (#1361).
            if !there.isEmpty { line.clip(to: Path { path in there.forEach { path.addRect($0.insetBy(dx: -PolkaSpace.xs, dy: -PolkaSpace.xs)) } }, options: .inverse) }
            line.stroke(PolkaWholeBracket().path(in: frame), with: .color(PolkaColor.pencil), style: PolkaWholeBracket.line)
            guard run.opens else { continue }
            let drawing = context
            let free = PolkaWholeMarks.room(on: frame, past: there, gap: PolkaSpace.xs, least: PolkaSpace.xxxl * 2)
            let room = free.upperBound - free.lowerBound - PolkaSpace.lg
            let name = PolkaWholeMarks.name(of: phrase, room: room) { name in
                drawing.resolve(Self.hand(name)).measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity)).width
            }
            if let name { write(name, at: CGPoint(x: free.lowerBound + PolkaSpace.sm, y: y), room: room, in: &context) }
        }
    }

    /// A name on its mark, on the page's own paper: two lines stand too near for it to go beside the mark. One longer than its `room` ends in «…».
    private func write(_ name: String, at start: CGPoint, room: CGFloat, in context: inout GraphicsContext) {
        let words = context.resolve(Self.hand(name))
        let size = words.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity))
        let width = min(size.width, room)
        context.fill(Path(CGRect(x: start.x - PolkaSpace.xs, y: start.y - PolkaSpace.sm, width: width + PolkaSpace.sm, height: PolkaSpace.lg)),
                     with: .color(PolkaColor.page))
        context.draw(words, in: CGRect(x: start.x, y: start.y - size.height / 2, width: width, height: size.height))
    }

    /// A name in the musician's hand, at the size of the names in the notes whatever the system's text size.
    private static func hand(_ name: String) -> Text {
        Text(name).font(PolkaType.handMark.sized(PolkaMeasure.phraseName).fixedFont).foregroundStyle(PolkaColor.pencil)
    }

    static let dotted = StrokeStyle(lineWidth: PolkaMeasure.leadBarEdge, lineCap: .round, dash: [0, PolkaSpace.xs + PolkaSpace.xxs])
}

/// A phrase's bracket: a line over it with its ends turned down.
struct PolkaWholeBracket: Shape {
    static let line = StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, lineCap: .round, lineJoin: .round)

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        return path
    }
}

/// What the marks of the whole piece mean, only those that are there, and what a touch does; with none of them that the
/// musician has no phrases yet (canvas B-16).
struct PolkaWholeLegend: View {
    let marks: PolkaWholeMarks
    /// The words' key of what a touch does.
    let hint: String
    let text: UIText

    var body: some View {
        if marks.kinds.isEmpty {
            Text(text["polkaPiece.whole.empty"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .frame(maxWidth: .infinity)
        } else {
            VStack(alignment: .leading, spacing: PolkaSpace.md) {
                PolkaFlow(spacing: PolkaSpace.xxxl, lineSpacing: PolkaSpace.sm) {
                    ForEach(marks.kinds) { kind in
                        HStack(spacing: PolkaSpace.sm) {
                            sample(kind).frame(width: PolkaSpace.xxxl, height: PolkaSize.placeSwatch.height).accessibilityHidden(true)
                            Text(text["polkaPiece.whole.\(kind.rawValue)"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                Text(text[hint]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func sample(_ kind: PolkaWholeMarks.Kind) -> some View {
        switch kind {
        case .phrases: PolkaWholeBracket().stroke(PolkaColor.pencil, style: PolkaWholeBracket.line).frame(height: PolkaSpace.xs)
        case .place: PolkaPlaceSwatch()
        case .named: Text(text["polkaPiece.whole.named.sample"]).polkaText(PolkaType.handMark.sized(PolkaMeasure.phraseName)).foregroundStyle(PolkaColor.pencil)
        case .coloured: Rectangle().fill(Color(polka: marks.coloured.lazy.compactMap { HighlightInk(kept: $0.colour)?.paint }.first ?? PolkaFill.pink))
        case .worked:
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: 0, y: proxy.size.height / 2))
                    path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height / 2))
                }
                .stroke(PolkaColor.textMuted, style: PolkaWholeMarksView.dotted)
            }
        }
    }
}
