import SwiftUI

/// Over the keys, what an open hint says of them (canvas ZV-19 to ZV-21): a bracket over where it is played, the 1 of the first sound and a
/// little house over every home key.
struct PolkaPianoSigns: View, Equatable {
    let range: RecordingPianoRange
    let marks: RecordingKeyMarks

    var body: some View {
        Canvas { context, size in
            if let region = marks.region { bracket(region, in: &context, size) }
            for key in marks.first { number(key, in: &context, size) }
            for key in marks.homes(in: range) { house(key, in: &context, size) }
        }
        .accessibilityHidden(true)
    }

    private func bracket(_ region: ClosedRange<Int>, in context: inout GraphicsContext, _ size: CGSize) {
        let foot = size.height - PolkaRecordMeasure.markGap
        let left = range.frame(of: region.lowerBound, in: size).minX + PolkaRecordMeasure.markLine / 2
        let right = range.frame(of: region.upperBound, in: size).maxX - PolkaRecordMeasure.markLine / 2
        let path = Path { path in
            path.move(to: CGPoint(x: left, y: foot))
            path.addLine(to: CGPoint(x: left, y: foot - PolkaRecordMeasure.markRise))
            path.addLine(to: CGPoint(x: right, y: foot - PolkaRecordMeasure.markRise))
            path.addLine(to: CGPoint(x: right, y: foot))
        }
        context.stroke(path, with: .color(PolkaColor.app), style: StrokeStyle(lineWidth: PolkaRecordMeasure.markLine, lineCap: .round, lineJoin: .round))
    }

    private func number(_ key: Int, in context: inout GraphicsContext, _ size: CGSize) {
        let disc = PolkaRecordMeasure.markDisc
        let middle = CGPoint(x: range.frame(of: key, in: size).midX, y: size.height - PolkaRecordMeasure.markMiddle)
        context.fill(Path(ellipseIn: CGRect(x: middle.x - disc / 2, y: middle.y - disc / 2, width: disc, height: disc)), with: .color(PolkaColor.app))
        let one = Text(verbatim: "1").font(PolkaType.appLabel.sized(PolkaRecordMeasure.markNumber).fixedFont).foregroundColor(PolkaColor.onInk)
        context.draw(one, at: middle)
    }

    private func house(_ key: Int, in context: inout GraphicsContext, _ size: CGSize) {
        let middle = range.frame(of: key, in: size).midX
        let half = PolkaRecordMeasure.markHouse / 2
        let foot = size.height - PolkaRecordMeasure.markHouseFoot
        let top = foot - PolkaRecordMeasure.markHouseHeight
        let path = Path { path in
            path.move(to: CGPoint(x: middle - half, y: foot))
            path.addLine(to: CGPoint(x: middle - half, y: top + PolkaRecordMeasure.markHouseRoof))
            path.addLine(to: CGPoint(x: middle, y: top))
            path.addLine(to: CGPoint(x: middle + half, y: top + PolkaRecordMeasure.markHouseRoof))
            path.addLine(to: CGPoint(x: middle + half, y: foot))
            path.closeSubpath()
        }
        context.fill(path, with: .color(PolkaColor.app))
    }
}

/// What stands over a row of the wave: the musician's bookmarks (PolkaRecordingBrackets), or in the segment's rows, while «Бас и
/// аккорды» is open, the basses (canvas ZV-22, which has no flag's name over them).
struct PolkaRecordingOverRow: View {
    let session: PolkaRecordingSession
    @ObservedObject private var hints: RecordingHints
    let rows: RecordingWaveRows
    let row: Int
    let height: CGFloat

    init(session: PolkaRecordingSession, rows: RecordingWaveRows, row: Int, height: CGFloat) {
        self.session = session
        hints = session.hints
        self.rows = rows
        self.row = row
        self.height = height
    }

    var body: some View {
        let basses = hints.open == .bass ? (hints.answer?.bass?.places ?? []).filter { rows.holds($0.startMs, in: row) } : []
        if basses.isEmpty {
            PolkaRecordingBrackets(session: session, bookmarks: session.bookmarks, rows: rows, row: row)
        } else {
            PolkaRecordingBasses(session: session, hints: hints, basses: basses, starts: basses.map { rows.x(of: $0.startMs, in: row) },
                                 width: rows.width, height: height)
        }
    }
}

/// The basses of the segment over a row of the wave (canvas ZV-22): each a dashed line in the app's colour down the bars, for the app only
/// guesses it, under a tag with its name. A touch of a tag opens its chord on the keyboard, another closes it.
private struct PolkaRecordingBasses: View {
    let session: PolkaRecordingSession
    @ObservedObject var hints: RecordingHints
    let basses: [RecordingHintsAnswer.Bass.Place]
    let starts: [Double]
    let width: Double
    let height: CGFloat

    private var text: UIText { session.text }

    var body: some View {
        let tags = PolkaRecordingBassTags.places(starts, width: width)
        ZStack(alignment: .topLeading) {
            ForEach(Array(basses.enumerated()), id: \.element.id) { index, bass in
                line.offset(x: starts[index] - PolkaMeasure.placeEdge / 2, y: -PolkaRecordMeasure.bassFoot)
                if let place = tags[index] {
                    tag(bass).frame(maxWidth: place.upperBound - place.lowerBound, alignment: .leading)
                        .offset(x: place.lowerBound, y: -PolkaRecordMeasure.bassFoot - (PolkaRecordMeasure.bassHeight + PolkaSize.touchMin) / 2)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(text["polkaRecording.hints.bass"])
    }

    private var line: some View {
        PolkaVerticalLine().stroke(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.placeEdge, dash: [PolkaSpace.xs, PolkaSpace.xs]))
        .frame(width: PolkaMeasure.placeEdge, height: height + PolkaRecordMeasure.bassFoot)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func tag(_ bass: RecordingHintsAnswer.Bass.Place) -> some View {
        let chosen = hints.bass == bass.startMs
        let shape = RoundedRectangle(cornerRadius: PolkaRecordMeasure.bassRadius)
        return Button {
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            hints.toggle(bass: bass.startMs)
            if hints.place != nil { UIAccessibility.post(notification: .announcement, argument: bass.chord) }
        } label: {
            Text(bass.name).polkaText(PolkaType.appLabel.sized(PolkaRecordMeasure.bassName))
                .lineLimit(1).minimumScaleFactor(PolkaBar.leastScale)
                .foregroundStyle(PolkaColor.app)
                .padding(.horizontal, PolkaRecordMeasure.bassInset)
                .frame(height: PolkaRecordMeasure.bassHeight)
                .background(chosen ? PolkaColor.appBg : PolkaColor.raised, in: shape)
                .overlay {
                    shape.strokeBorder(PolkaColor.app, style: StrokeStyle(lineWidth: PolkaMeasure.controlBorderWidth, dash: [PolkaSpace.xs, PolkaSpace.xs]))
                }
                .frame(minWidth: PolkaSize.touchMin, alignment: .leading)
                .frame(height: PolkaSize.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(PolkaPressStyle())
        // One line in the room over a row, which does not grow.
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel(text.format("polkaRecording.hints.bass.tag", NoteNaming.said(bass.name, text), session.exact(bass.startMs)))
        .accessibilityHint(text["polkaRecording.hints.bass.tag.hint"])
        .polkaSelected(chosen)
        .accessibilityIdentifier("ml-recording-bass")
    }
}

/// Where the basses' tags stand along a row.
enum PolkaRecordingBassTags {
    /// Each from its bass to the tag after it, held within a row `width` wide; nil for one whose touch would lie over the tag before: its line
    /// stays, and the wave made closer gives it its tag.
    static func places(_ starts: [Double], width: Double) -> [Range<Double>?] {
        let least = Double(PolkaSize.touchMin)
        var last = -Double.infinity
        let from: [Double?] = starts.map { start in
            let place = max(0, min(start, width - least))
            guard place >= last + least else { return nil }
            last = place
            return place
        }
        return from.indices.map { index in
            from[index].map { start in start..<(from[(index + 1)...].lazy.compactMap { $0 }.first ?? max(width, start + least)) }
        }
    }
}
