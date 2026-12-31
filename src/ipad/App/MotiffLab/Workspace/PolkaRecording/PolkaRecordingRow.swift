import SwiftUI

/// One row of the wave (canvas ZV-01): its bars about a thin line, `ink` within the segment and `control-border` outside it, all `ink` with
/// no segment; nothing is drawn anew for having been heard. The segment as a place in the notes (`band` with corner brackets), growing
/// behind the cursor while its end is open, and the one it replaces dashed while a new one is drawn (R-02); the red cursor with its knob,
/// which says its time while it is dragged (R-04), and its dot under the bars, among the dots at the sounds' starts, the sound chosen denser than the segment (canvas ZV-13); the time written under the row (PolkaWaveMarks.swift); over
/// it the bookmarks' brackets or the basses of an open hint (PolkaRecordingOverRow) and the handles under the segment's edges. A touch puts the
/// cursor there; what a finger moved along it does is the wave's one gesture's (PolkaRecordingTouches), told where the row's bars lie
/// (`PolkaRecordingBarsKey`). For VoiceOver the row is one element, «Запись с 0:00 по 0:10», that says where the cursor is, moves it a
/// tenth of a second by a swipe up or down, takes it to the row's start and has the ways without a finger's gesture as actions: the
/// segment's edges at the cursor, the wave closer or farther. Each handle is an element of its own that moves its edge a tenth.
struct PolkaRecordingRow: View {
    /// How tall a row's bars are and how they stand.
    struct Look: Equatable {
        let height: CGFloat
        let barStep: CGFloat
        let barWidth: CGFloat

        /// A video's whole sound in one row (B-152).
        static let video = Look(height: PolkaMeasure.waveRowHeight, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)

        init(height: CGFloat, barStep: CGFloat, barWidth: CGFloat) {
            self.height = height
            self.barStep = barStep
            self.barWidth = barWidth
        }

        /// A row of the recording's screen: its bars wider apart once each of the wave's levels has a bar of its own.
        init(_ rows: RecordingWaveRows) {
            let level = CGFloat(rows.width) * CGFloat(RecordingWave.fine) / CGFloat(rows.rowLength)
            let step = max(PolkaMeasure.waveBarStep, level)
            self.init(height: PolkaRecordMeasure.waveRow, barStep: step, barWidth: step * PolkaMeasure.waveBarWidth / PolkaMeasure.waveBarStep)
        }

        /// The segment's tint and the cursor reach past the bars, above and below (ZV-01: by 12 and by 16).
        var tintHeight: CGFloat { height + PolkaSpace.md * 2 }
        var lineHeight: CGFloat { height + PolkaSpace.lg * 2 }
    }

    @ObservedObject var session: PolkaRecordingSession
    let layout: RecordingWaveLayout
    let row: Int
    let look: Look

    private var rows: RecordingWaveRows { layout.rows }
    private var player: RecordingPlayer { session.player }
    private var text: UIText { session.text }

    var body: some View {
        // The bookmarks over the row and outside its one element: each is a button of its own, each handle an element.
        element(rows.range(of: row))
            .overlay(alignment: .topLeading) { PolkaRecordingOverRow(session: session, rows: rows, row: row, height: look.height) }
    }

    /// The row's one element for VoiceOver: its bars with what is drawn over them and the time under them, the handles
    /// over it.
    private func element(_ held: Range<Int>) -> some View {
        VStack(alignment: .leading, spacing: PolkaRecordMeasure.timeGap) {
            ZStack(alignment: .leading) {
                segment
                if session.segmentOpen {
                    PolkaRecordingFollowing(session: session) { heard in
                        ZStack(alignment: .leading) { grown(heard) }
                    }
                }
                if let sound = session.sounds.chosen, let span = rows.span(of: sound, in: row) {
                    PolkaRecordingSoundBand(span: span, height: look.tintHeight)
                }
                Rectangle().fill(PolkaColor.controlBorder)
                    .frame(width: rows.x(of: held.upperBound, in: row), height: PolkaSize.lineWidth)
                bars
                PolkaRecordingDots(session.sounds.shown, segment: session.wholeSegment, rows: rows, row: row).equatable()
                    .offset(y: look.height / 2 + PolkaRecordMeasure.cursorDotGap)
                PolkaRecordingFollowing(session: session) { heard in
                    ZStack(alignment: .leading) { sound(heard) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: look.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { touch in session.touch(at: rows.moment(at: touch.location.x, in: row)) })
            .polkaListTouch { place in session.touch(at: rows.moment(at: place.x, in: row)) }
            .modifier(PolkaRecordingRowReach(session: session, rows: rows, row: row))
            PolkaWaveLabels(rows: rows, row: row, text: text, covered: covered)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaRecording.row", PolkaWaveLabels.time(held.lowerBound, text), PolkaWaveLabels.time(held.upperBound, text)))
        .accessibilityValue(text.format("polkaRecording.position", session.exact(player.heard), SourceLayers.duration(player.length)))
        .accessibilityHint(text["polkaRecording.row.hint"])
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAdjustableAction { direction in session.step(later: direction == .increment) }
        .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.place(at: held.lowerBound) }
        .accessibilityActions { actions }
        .overlay(alignment: .topLeading) { handles }
    }

    @ViewBuilder private var actions: some View {
        Button(text["polkaRecording.edge.startHere"]) { session.markEdge(.start) }
        Button(text["polkaRecording.edge.endHere"]) { session.markEdge(.end) }
        Button(text["polkaRecording.wave.cursor"]) { session.sheet.follow(player.heard) }
        if layout.canCloser { Button(text["polkaRecording.zoom.closer"]) { session.scale(closer: true) } }
        if layout.canFarther { Button(text["polkaRecording.zoom.farther"]) { session.scale(closer: false) } }
    }

    /// The row's bars, those of the segment in `ink`.
    @ViewBuilder private var bars: some View {
        if let wave = session.sounds.wave {
            let chosen = session.wholeSegment.map { rows.span(of: $0, in: row) }
            PolkaRecordingBars(wave: wave, rows: rows, row: row, lit: chosen == nil, look: look).equatable()
            if let span = chosen ?? nil {
                PolkaRecordingBars(wave: wave, rows: rows, row: row, lit: true, look: look).equatable()
                    .mask(alignment: .leading) { Rectangle().frame(width: span.upperBound - span.lowerBound).offset(x: span.lowerBound) }
            }
        }
    }

    /// The whole segment in this row, and the one a new segment being drawn replaces, dashed.
    @ViewBuilder private var segment: some View {
        if let replaced = session.replaced, let span = rows.span(of: replaced, in: row) {
            PolkaWavePlace(span: span, height: look.tintHeight, replaced: true)
        }
        if let whole = session.wholeSegment { place(whole, start: whole.lowerBound) }
    }

    /// A stretch of the segment in this row as a place in the notes, its brackets where its start and its end are here.
    @ViewBuilder
    private func place(_ stretch: Range<Int>, start: Int) -> some View {
        if let span = rows.span(of: stretch, in: row) {
            let edges = rows.edges(of: stretch, in: row)
            let whole = session.wholeSegment != nil
            PolkaWavePlace(span: span, height: look.tintHeight,
                           opens: edges.start != nil && (whole || stretch.lowerBound == start),
                           closes: edges.end != nil && (whole || stretch.upperBound == start))
        }
    }

    /// A segment whose end is open, grown to the cursor (R-06), its brackets at its start.
    @ViewBuilder
    private func grown(_ heard: Int) -> some View {
        if let start = session.edges.moment(of: .start), let grown = session.grown(at: heard) { place(grown, start: start) }
    }

    /// What moves with the sound in this row: the cursor.
    @ViewBuilder
    private func sound(_ heard: Int) -> some View {
        if rows.holds(heard, in: row) {
            let dragged = session.drawing.map { $0.drew && $0.taken == .cursor } ?? false
            PolkaWaveCursor(x: rows.x(of: heard, in: row), height: look.lineHeight,
                            told: dragged ? text.format("polkaRecording.cursor.follows", session.exact(heard)) : nil,
                            dot: PolkaRecordMeasure.cursorDotGap)
        }
    }

    /// What the whole segment draws over the times under this row: its handles' rings and its corner brackets, each
    /// with the kit's least gap round it (E-recscreen-30).
    private var covered: [ClosedRange<Double>] {
        guard let whole = session.wholeSegment else { return [] }
        let at = session.handles(in: row, of: rows)
        let edges = rows.edges(of: whole, in: row)
        let ring = Double(PolkaMeasure.placeRing / 2 + PolkaSpace.xs)
        let arm = Double(PolkaMeasure.placeBracket + PolkaSpace.xs)
        let gap = Double(PolkaSpace.xs)
        let rings = [at.start, at.end].compactMap { handle in handle.map { ($0 - ring)...($0 + ring) } }
        let brackets = [edges.start.map { ($0 - gap)...($0 + arm) }, edges.end.map { ($0 - arm)...($0 + gap) }]
        return rings + brackets.compactMap { $0 }
    }

    /// The whole segment's handles under its edges in this row (R-01), spread apart while it is short here; for
    /// VoiceOver each is «Начало участка» or «Конец участка» with its time, a swipe up or down moving it a tenth.
    private var handles: some View {
        let at = session.handles(in: row, of: rows)
        return ZStack(alignment: .topLeading) {
            handle(.start, at: at.start)
            handle(.end, at: at.end)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder
    private func handle(_ edge: RecordingSegment.Edge, at x: Double?) -> some View {
        if let x, let moment = session.edges.moment(of: edge) {
            PolkaWaveRing()
                .offset(x: x - PolkaSize.touchMin / 2, y: (look.height + look.tintHeight - PolkaSize.touchMin) / 2)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(text[edge == .start ? "polkaRecording.edge.start" : "polkaRecording.edge.end"])
                .accessibilityValue(session.exact(moment))
                .accessibilityAdjustableAction { direction in session.edges.nudge(edge, later: direction == .increment) }
                .accessibilityActions {
                    ForEach([true, false], id: \.self) { later in
                        if let start = session.sounds.start(beside: moment, later: later) {
                            Button(text[later ? "polkaRecording.edge.nextSound" : "polkaRecording.edge.previousSound"]) { session.edges.lead(edge, to: start) }
                        }
                    }
                }
        }
    }
}

/// A row's bars in one colour, `ink` for those that are `lit`. The same bars are not made again when the row is drawn anew
/// (it compares equal: the wave's levels are the same array), so the sound moving over them costs no reading of levels.
struct PolkaRecordingBars: View, Equatable {
    let wave: RecordingWave
    let rows: RecordingWaveRows
    let row: Int
    let lit: Bool
    let look: PolkaRecordingRow.Look

    var body: some View {
        let columns = Int(rows.width / look.barStep)
        let from = rows.range(of: row).lowerBound
        let heights = wave.columns(columns, from: from, to: from + rows.rowLength).prefix(rows.bars(in: row, of: columns))
        PolkaRecordingBarsShape(heights: Array(heights), look: look).fill(lit ? PolkaColor.ink : PolkaColor.controlBorder)
    }
}

/// The bars of a row about its middle (canvas ZV-01: 2.48 wide, 4 apart, round ends): each
/// as high as its share of the row, and never lower than it is wide, so silence is a dot.
struct PolkaRecordingBarsShape: Shape {
    let heights: [Double]
    let look: PolkaRecordingRow.Look

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = look.barWidth
        for (index, share) in heights.enumerated() {
            let height = max(width, rect.height * share)
            let bar = CGRect(x: rect.minX + CGFloat(index) * look.barStep, y: rect.midY - height / 2, width: width, height: height)
            path.addRoundedRect(in: bar, cornerSize: CGSize(width: width / 2, height: width / 2))
        }
        return path
    }
}
