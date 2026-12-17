import SwiftUI

/// The recording's wave (canvas B-145, B-118; brief 4.13.10): the whole recording in rows one under another, a second
/// as wide in each (`RecordingWaveRows`), in one scroll; under them, always in view, the line that says what stands in
/// the way of the sound or what the next step is (`PolkaRecordingSession.hint`). A touch of a row puts the sound there.
/// While the sound plays, the row it enters is brought into view, and so is the row of the sound after any change. Until
/// the recording's length is known (its sound still being opened, or not to be had) there are no rows, only the line.
struct PolkaRecordingWaveView: View {
    @ObservedObject var session: PolkaRecordingSession

    /// The wave's margin at either side (B-145: 32).
    private static let margin = PolkaSpace.lg * 2

    /// What the following of the sound starts anew for.
    private struct Follow: Equatable {
        let playing: Bool
        let rows: RecordingWaveRows
    }

    var body: some View {
        VStack(spacing: 0) {
            if session.player.length > 0 {
                GeometryReader { proxy in
                    rows(RecordingWaveRows(length: session.player.length, width: proxy.size.width - Self.margin * 2,
                                           secondWidth: PolkaMeasure.waveSecondWidth))
                }
            } else {
                Color.clear
            }
            hint
        }
        .background(PolkaColor.paper)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-wave")
    }

    private func rows(_ rows: RecordingWaveRows) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: PolkaMeasure.waveRowGap) {
                    ForEach(0..<rows.count, id: \.self) { row in
                        PolkaRecordingRow(session: session, rows: rows, row: row).id(row)
                    }
                }
                .padding(.horizontal, Self.margin)
                // Room for the sound's time over the first row, as between two rows.
                .padding(.top, PolkaMeasure.waveRowGap + PolkaSpace.lg)
                .padding(.bottom, PolkaSpace.xxl)
            }
            .onChange(of: session.moves) { _, _ in scroll.scrollTo(rows.row(of: session.player.heard)) }
            .task(id: Follow(playing: session.player.state == .playing, rows: rows)) { await follow(rows, scroll) }
        }
    }

    /// While the sound plays: the row it has entered is brought into view, looked for a few times a second (the player
    /// reports no position), and with each look VoiceOver's words for the sound's place are made true. Ends with the
    /// playing.
    private func follow(_ rows: RecordingWaveRows, _ scroll: ScrollViewProxy) async {
        var shown = rows.row(of: session.player.heard)
        while !Task.isCancelled, session.player.state == .playing {
            try? await Task.sleep(for: .seconds(RecordingWaveRows.followEvery))
            session.publishChange(forVoiceOver: UIAccessibility.isVoiceOverRunning)
            let row = rows.row(of: session.player.heard)
            guard row != shown, !Task.isCancelled else { continue }
            shown = row
            scroll.scrollTo(row)
        }
    }

    @ViewBuilder private var hint: some View {
        if let hint = session.hint {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                PolkaIcon(.info)
                Text(hint).polkaText(PolkaType.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, Self.margin)
            .padding(.vertical, PolkaSpace.md)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("ml-recording-hint")
        }
    }
}

/// What shows where the sound is (the wave's line and its time, the bars heard, the place block's «с 0:42»): drawn anew
/// with each frame while the sound plays, and while it stands once for each change the session counts (`moves`). The
/// player publishes no position, so nothing else on the screen is drawn again as the sound moves.
struct PolkaRecordingFollowing<Content: View>: View {
    @ObservedObject var session: PolkaRecordingSession
    @ViewBuilder let content: (_ heard: Int) -> Content

    var body: some View {
        TimelineView(.animation(paused: session.player.state != .playing)) { frame in
            content(session.heard(at: frame.date))
        }
    }
}

/// One row of the wave (canvas B-145): its bars about a thin line, those heard so far in `ink` and the rest in
/// `control-border` (kit rules, «Итоги проверки»); the segment, tinted `band` between its `edge` lines once it has both
/// ends and hatched from its start to the sound while its end is open; the sound's line with its time over it; the time
/// written under the row. For VoiceOver the row is one element, «Запись с 0:00 по 0:40», that says where the sound is,
/// moves it a step by a swipe up or down and takes it to the row's start.
struct PolkaRecordingRow: View {
    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int

    /// The segment's tint and the sound's line reach past the bars, above and below (B-145: by 12 and by 16).
    private static let tintHeight = PolkaMeasure.waveRowHeight + PolkaSpace.md * 2
    private static let lineHeight = PolkaMeasure.waveRowHeight + PolkaSpace.lg * 2

    private var player: RecordingPlayer { session.player }
    private var text: UIText { session.text }

    var body: some View {
        let held = rows.range(of: row)
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            ZStack(alignment: .leading) {
                segment
                Rectangle().fill(PolkaColor.controlBorder)
                    .frame(width: rows.x(of: held.upperBound, in: row), height: PolkaSize.lineWidth)
                if let wave = session.wave {
                    PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: false).equatable()
                }
                PolkaRecordingFollowing(session: session) { heard in
                    ZStack(alignment: .leading) { sound(heard) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: PolkaMeasure.waveRowHeight)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { touch in session.place(at: rows.moment(at: touch.location.x, in: row)) })
            labels(held)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaRecording.row", SourceLayers.duration(held.lowerBound), SourceLayers.duration(held.upperBound)))
        .accessibilityValue(text.format("polkaRecording.position", SourceLayers.duration(player.heard), SourceLayers.duration(player.length)))
        .accessibilityHint(text["polkaRecording.row.hint"])
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAdjustableAction { direction in session.step(later: direction == .increment) }
        .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.place(at: held.lowerBound) }
    }

    /// The segment in this row: tinted between its ends once it has both, and its edges where they stand here.
    @ViewBuilder private var segment: some View {
        if let segment = player.segment {
            if let end = segment.end, let span = rows.span(of: segment.start..<end, in: row) {
                RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.band)
                    .frame(width: span.upperBound - span.lowerBound, height: Self.tintHeight)
                    .offset(x: span.lowerBound)
            }
            edge(at: segment.start)
            if let end = segment.end { edge(at: end) }
        }
    }

    @ViewBuilder
    private func edge(at moment: Int) -> some View {
        if rows.row(of: moment) == row {
            Rectangle().fill(PolkaColor.edge)
                .frame(width: PolkaMeasure.placeEdge, height: Self.tintHeight)
                .offset(x: rows.x(of: moment, in: row) - PolkaMeasure.placeEdge / 2)
        }
    }

    /// What moves with the sound in this row: the bars heard so far, the hatching of a segment whose end is open, from
    /// its start to the sound, and in the row the sound is in its line and its time.
    @ViewBuilder
    private func sound(_ heard: Int) -> some View {
        let at = rows.x(of: heard, in: row)
        if let wave = session.wave {
            PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: true).equatable()
                .mask(alignment: .leading) { Rectangle().frame(width: at) }
        }
        if let segment = player.segment, segment.end == nil, heard > segment.start,
           let span = rows.span(of: segment.start..<heard, in: row) {
            PolkaRecordingStripes().fill(PolkaColor.band)
                .frame(width: span.upperBound - span.lowerBound, height: Self.tintHeight)
                .clipped()
                .offset(x: span.lowerBound)
        }
        if rows.row(of: heard) == row {
            Rectangle().fill(PolkaColor.ink)
                .frame(width: PolkaMeasure.soundLine, height: Self.lineHeight)
                .offset(x: at - PolkaMeasure.soundLine / 2)
            Text(SourceLayers.duration(heard))
                .polkaText(PolkaType.appLabel).monospacedDigit()
                .foregroundStyle(PolkaColor.paper)
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minWidth: PolkaMeasure.waveFlagWidth, minHeight: PolkaMeasure.waveFlagHeight)
                .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                .fixedSize()
                .frame(width: 0)
                .offset(x: at, y: -(Self.lineHeight + PolkaMeasure.waveFlagHeight) / 2)
        }
    }

    /// The time under the row, each where its moment stands; the row's end is written up to it, the rest from theirs.
    private func labels(_ held: Range<Int>) -> some View {
        ZStack(alignment: .leading) {
            ForEach(rows.labels(of: row), id: \.self) { moment in
                Text(SourceLayers.duration(moment))
                    .polkaText(PolkaType.caption).monospacedDigit()
                    .foregroundStyle(PolkaColor.textMuted)
                    .fixedSize()
                    .frame(width: 0, alignment: moment > held.lowerBound && moment == held.upperBound ? .trailing : .leading)
                    .offset(x: rows.x(of: moment, in: row))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A row's bars in one colour, `ink` for what was heard. The same bars are not made again when the row is drawn anew
/// (it compares equal: the wave's levels are the same array), so the sound moving over them costs no reading of levels.
struct PolkaRecordingBars: View, Equatable {
    let wave: RecordingWave
    let rows: RecordingWaveRows
    let row: Int
    let heard: Bool

    var body: some View {
        let columns = Int(rows.width / PolkaMeasure.waveBarStep)
        let from = rows.range(of: row).lowerBound
        let heights = wave.columns(columns, from: from, to: from + rows.rowLength).prefix(rows.bars(in: row, of: columns))
        PolkaRecordingBarsShape(heights: Array(heights)).fill(heard ? PolkaColor.ink : PolkaColor.controlBorder)
    }
}

/// The bars of a row about its middle (canvas B-145: 2.48 wide, 4 apart, round ends): each as high as its share of the
/// row, and never lower than it is wide, so silence is a dot.
struct PolkaRecordingBarsShape: Shape {
    let heights: [Double]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let width = PolkaMeasure.waveBarWidth
        for (index, share) in heights.enumerated() {
            let height = max(width, rect.height * share)
            let bar = CGRect(x: rect.minX + CGFloat(index) * PolkaMeasure.waveBarStep, y: rect.midY - height / 2, width: width, height: height)
            path.addRoundedRect(in: bar, cornerSize: CGSize(width: width / 2, height: width / 2))
        }
        return path
    }
}

/// The hatching of a segment whose end is not set yet (canvas B-145): slanted stripes, one filled and one clear, each
/// `wave-open-stripe` wide, counted from the left so that they stand still while the right side follows the sound.
struct PolkaRecordingStripes: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let stripe = PolkaMeasure.waveOpenStripe
        var x = rect.minX - rect.height
        while x < rect.maxX {
            path.move(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x + rect.height, y: rect.minY))
            path.addLine(to: CGPoint(x: x + rect.height + stripe, y: rect.minY))
            path.addLine(to: CGPoint(x: x + stripe, y: rect.maxY))
            path.closeSubpath()
            x += stripe * 2
        }
        return path
    }
}
