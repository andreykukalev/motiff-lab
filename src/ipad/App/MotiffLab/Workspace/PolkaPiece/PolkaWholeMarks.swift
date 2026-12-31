import SwiftUI

/// What the musician has in the piece, as the whole piece shows it: their own sections, else their phrases, the chosen place, the stretches
/// they worked at, the places they named, the bars they coloured, the line «Сыграть сразу» took, and the stretch whose notes are hidden, which the picture leaves out too (PolkaWholePicture).
struct PolkaWholeMarks: Equatable {
    /// Their own sections, which stand where the phrases do and so in their stead.
    var sections: [OwnReadingAnswer.Section] = []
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
        case sections, phrases, place, worked, named, coloured

        var id: String { rawValue }
    }

    var kinds: [Kind] {
        Kind.allCases.filter { kind in
            switch kind {
            case .sections: !sections.isEmpty
            case .phrases: !phrases.isEmpty
            case .place: place != nil
            case .worked: !worked.isEmpty
            case .named: !named.isEmpty
            case .coloured: !coloured.isEmpty
            }
        }
    }

    /// The sections alone, as they stand while they are marked or the app's version is beside them (canvas VP-05…VP-12).
    var sectionsAlone: PolkaWholeMarks { PolkaWholeMarks(sections: sections, hidden: hidden) }

    /// What VoiceOver says of the bar `ticks`: the section, the phrase and the named places that start in it, that it is in the place, that the musician
    /// worked there and coloured it, that its notes are hidden.
    func words(of ticks: Range<Double>, beats: BarBeats, _ text: UIText) -> String {
        let sectionStarts = sections.filter { ticks.contains($0.onset) }
            .map { text.format("polkaPiece.whole.sectionStarts", $0.name ?? text["polkaPiece.playNow.section"], $0.addressSpoken) }
        let starts = sectionStarts + phrases.filter { ticks.contains($0.onset) }.map { PhrasePlace(unit: $0).spoken(in: beats, text) }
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
/// over the notes: no mark engraves them again. The musician's sections are PolkaWholeSectionsView's.
struct PolkaWholeMarksView: View {
    let marks: PolkaWholeMarks
    let pen: PolkaWholePen

    private var bars: PolkaWholeBars { pen.bars }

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

    private func name(_ named: PlaceNameSign, in context: inout GraphicsContext) {
        guard let run = bars.runs(of: named.place).first,
              let line = bars.lines.first(where: { $0.contains(CGPoint(x: run.frame.midX, y: run.frame.midY)) }) else { return }
        pen.write(named.name, at: CGPoint(x: run.frame.minX + PolkaSpace.xs, y: pen.under(run)), room: line.maxX - run.frame.minX - PolkaSpace.xs, in: &context)
    }

    private func dots(_ ticks: Range<Double>, in context: inout GraphicsContext) {
        for run in bars.runs(of: ticks) {
            let y = pen.under(run)
            var line = Path()
            line.move(to: CGPoint(x: run.frame.minX, y: y))
            line.addLine(to: CGPoint(x: run.frame.maxX, y: y))
            context.stroke(line, with: .color(PolkaColor.textMuted), style: Self.dotted)
        }
    }

    private func bracket(_ phrase: PhraseUnit, in context: inout GraphicsContext) {
        for run in bars.runs(of: phrase.onset..<phrase.end) {
            let frame = pen.bracket(over: run)
            pen.draw(PolkaWholeBracket(), in: frame, with: PolkaColor.pencil, style: PolkaWholeBracket.line, on: &context)
            guard run.opens else { continue }
            let free = pen.room(on: frame)
            let room = free.upperBound - free.lowerBound - PolkaSpace.lg
            let drawing = context
            let name = PolkaWholeMarks.name(of: phrase, room: room) { PolkaWholePen.width(of: $0, in: drawing) }
            if let name { pen.write(name, at: CGPoint(x: free.lowerBound + PolkaSpace.sm, y: frame.minY), room: room, in: &context) }
        }
    }

    static let dotted = StrokeStyle(lineWidth: PolkaMeasure.leadBarEdge, lineCap: .round, dash: [0, PolkaSpace.xs + PolkaSpace.xxs])
}

/// What the marks of the whole piece mean, only those that are there, and what a touch does.
struct PolkaWholeLegend: View {
    let marks: PolkaWholeMarks
    /// The words' key of what a touch does.
    let hint: String
    let text: UIText

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if !marks.kinds.isEmpty {
                PolkaFlow(spacing: PolkaSpace.xxxl, lineSpacing: PolkaSpace.sm) {
                    ForEach(marks.kinds) { kind in PolkaWholeLegendLine(words: text["polkaPiece.whole.\(kind.rawValue)"]) { sample(kind) } }
                }
            }
            Text(text[hint]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func sample(_ kind: PolkaWholeMarks.Kind) -> some View {
        switch kind {
        case .sections, .phrases: PolkaWholeBracket().stroke(PolkaColor.pencil, style: PolkaWholeBracket.line).frame(height: PolkaSpace.xs)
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

/// A sample of a mark and what it means.
struct PolkaWholeLegendLine<Sample: View>: View {
    let words: String
    @ViewBuilder let sample: Sample

    var body: some View {
        HStack(spacing: PolkaSpace.sm) {
            sample.frame(width: PolkaSpace.xxxl, height: PolkaSize.placeSwatch.height).accessibilityHidden(true)
            Text(words).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.ink)
        }
        .accessibilityElement(children: .combine)
    }
}
