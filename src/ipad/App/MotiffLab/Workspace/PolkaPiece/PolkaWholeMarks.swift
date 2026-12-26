import SwiftUI

/// What the musician has in the piece, as the whole piece shows it: their own phrases, the chosen place, the stretches
/// they worked at, and the stretch whose notes are hidden, which the picture leaves out too (PolkaWholePicture).
struct PolkaWholeMarks: Equatable {
    var phrases: [PhraseUnit] = []
    var place: Range<Double>?
    var worked: [Range<Double>] = []
    var hidden: Range<Double>?

    /// A mark the legend explains; only those that are in the piece.
    enum Kind: String, CaseIterable, Identifiable {
        case phrases, place, worked

        var id: String { rawValue }
    }

    var kinds: [Kind] {
        Kind.allCases.filter { kind in
            switch kind {
            case .phrases: !phrases.isEmpty
            case .place: place != nil
            case .worked: !worked.isEmpty
            }
        }
    }

    /// What VoiceOver says of the bar `ticks`: the phrase that starts in it, that it is in the place, that the musician
    /// worked there, that its notes are hidden.
    func words(of ticks: Range<Double>, beats: BarBeats, _ text: UIText) -> String {
        let starts = phrases.filter { ticks.contains($0.onset) }.map { PhrasePlace(unit: $0).spoken(in: beats, text) }
        let said: [String?] = [place.flatMap { $0.overlaps(ticks) ? text["polkaPiece.whole.place"] : nil },
                               worked.contains { $0.overlaps(ticks) } ? text["polkaPiece.whole.worked"] : nil,
                               hidden.flatMap { $0.overlaps(ticks) ? text["closed.label"] : nil }]
        return (starts + said.compactMap { $0 }).joined(separator: ", ")
    }

    /// The phrase's name over its bracket where it has room there, else its number; nil where even that has none.
    static func name(of phrase: PhraseUnit, room: CGFloat, width: (String) -> CGFloat) -> String? {
        [phrase.name, String(phrase.number)].first { !$0.isEmpty && width($0) <= room }
    }
}

/// The marks over the picture of the whole piece (canvas B-07): a phrase as a pencil bracket over its lines with its name
/// by hand on it where it starts, the place as `band` in its corners, a dotted line under the bars worked at. Drawn
/// over the notes: no mark engraves them again.
struct PolkaWholeMarksView: View {
    let marks: PolkaWholeMarks
    let bars: PolkaWholeBars

    var body: some View {
        Canvas { context, _ in
            if let place = marks.place { band(place, in: &context) }
            for worked in marks.worked { dots(worked, in: &context) }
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

    private func dots(_ ticks: Range<Double>, in context: inout GraphicsContext) {
        for run in bars.runs(of: ticks) {
            let y = max(run.below, run.frame.maxY + PolkaSpace.xs) + PolkaSpace.xs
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
            context.stroke(PolkaWholeBracket().path(in: frame), with: .color(PolkaColor.pencil), style: PolkaWholeBracket.line)
            guard run.opens else { continue }
            let drawing = context
            let name = PolkaWholeMarks.name(of: phrase, room: frame.width - PolkaSpace.lg) { name in
                drawing.resolve(Self.hand(name)).measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity)).width
            }
            if let name { write(name, at: CGPoint(x: frame.minX + PolkaSpace.sm, y: y), in: &context) }
        }
    }

    /// A phrase's name on its bracket, on the page's own paper: two lines stand too near for it to go over the bracket.
    private func write(_ name: String, at start: CGPoint, in context: inout GraphicsContext) {
        let words = context.resolve(Self.hand(name))
        let width = words.measure(in: CGSize(width: CGFloat.infinity, height: CGFloat.infinity)).width
        context.fill(Path(CGRect(x: start.x - PolkaSpace.xs, y: start.y - PolkaSpace.sm, width: width + PolkaSpace.sm, height: PolkaSpace.lg)),
                     with: .color(PolkaColor.page))
        context.draw(words, at: start, anchor: .leading)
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
                Text(text["polkaPiece.whole.hint"]).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func sample(_ kind: PolkaWholeMarks.Kind) -> some View {
        switch kind {
        case .phrases: PolkaWholeBracket().stroke(PolkaColor.pencil, style: PolkaWholeBracket.line).frame(height: PolkaSpace.xs)
        case .place: PolkaPlaceSwatch()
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
