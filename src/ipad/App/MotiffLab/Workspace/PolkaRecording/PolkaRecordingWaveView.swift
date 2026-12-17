import SwiftUI

/// The recording's wave (canvas B-145, B-146, B-118; brief 4.13.10): over it the line that says how much of the
/// recording is on the screen, with the buttons that stretch it (PolkaRecordingZoomLine); the whole recording in rows
/// one under another, a second as wide in each (`RecordingWaveRows`), in one scroll, or, drawn close, one tall row that
/// shows a stretch of it (`RecordingWaveZoom`), with the cards of the segment's edges under it (PolkaRecordingEdges);
/// last, always in view, the line that says what stands in the way of the sound or what the next step is
/// (`PolkaRecordingSession.hint`). A touch puts the sound there; two fingers stretch the wave; a finger along the row
/// drawn close moves it. The wave follows the playing sound while the sound is in view: once the musician has moved
/// the wave away from it, the wave stays and «Вернуться к игре» stands over its foot (as the notes', B-66). What the
/// screen tells (`over`) stands over the wave's foot too, never over the line under it. Until the recording's length
/// is known (its sound still being opened, or not to be had) there is no wave, only the line.
struct PolkaRecordingWaveView<Over: View>: View {
    @ObservedObject var session: PolkaRecordingSession
    @ViewBuilder let over: () -> Over
    /// The wave follows the sound; off once the musician moved the wave away from the playing sound.
    @State private var following = true
    /// The rows of the whole recording in view.
    @State private var seen: Set<Int> = []
    /// The scale a pinch began at, and the zoom a drag along the row began at.
    @State private var pinchFrom: Double?
    @State private var dragFrom: RecordingWaveZoom?

    /// What the following of the sound starts anew for.
    private struct Follow: Equatable {
        let playing: Bool
        let rows: RecordingWaveRows
    }

    private var player: RecordingPlayer { session.player }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                if player.length > 0 {
                    PolkaRecordingZoomLine(session: session)
                    GeometryReader { proxy in
                        let width = max(0, proxy.size.width - PolkaRecordingWave.margin * 2)
                        wave(width: width, height: proxy.size.height)
                            .onChange(of: width, initial: true) { _, now in session.rowWidth = now }
                    }
                } else {
                    Color.clear
                }
            }
            .overlay {
                PolkaPieceOverFoot {
                    if player.state == .playing, !following { backToPlay }
                    over()
                }
            }
            if session.zoom != nil, session.wholeSegment != nil { PolkaRecordingEdges(session: session) }
            hint
            if session.sound == .missing { PolkaRecordingMissingSound(session: session) }
        }
        .background(PolkaColor.paper)
        .simultaneousGesture(pinch)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ml-wave")
    }

    @ViewBuilder
    private func wave(width: Double, height: CGFloat) -> some View {
        if let zoom = session.zoom {
            close(zoom.rows(width: width, length: player.length))
        } else {
            rows(RecordingWaveRows(length: player.length, width: width, secondWidth: PolkaMeasure.waveSecondWidth), height: height)
        }
    }

    // MARK: - The whole recording in rows

    /// The rows in one scroll, `height` high: each tells whether it is in view, for the following of the sound.
    private func rows(_ rows: RecordingWaveRows, height: CGFloat) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(spacing: PolkaMeasure.waveRowGap) {
                    ForEach(0..<rows.count, id: \.self) { row in
                        PolkaRecordingRow(session: session, rows: rows, row: row)
                            .onGeometryChange(for: Bool.self) { proxy in
                                let frame = proxy.frame(in: .scrollView)
                                return frame.maxY > 0 && frame.minY < height
                            } action: { shown in
                                if shown { seen.insert(row) } else { seen.remove(row) }
                            }
                            .id(row)
                    }
                }
                .padding(.horizontal, PolkaRecordingWave.margin)
                .padding(.top, PolkaRecordingWave.headroom)
                .padding(.bottom, PolkaSpace.xxl)
            }
            // The row of the sound is brought into view after any change, but not from under the musician who
            // scrolled away from the playing sound.
            .onChange(of: session.moves) { _, _ in
                if player.state != .playing { following = true }
                if following { scroll.scrollTo(rows.row(of: player.heard)) }
            }
            .onChange(of: following) { _, now in if now { scroll.scrollTo(rows.row(of: player.heard)) } }
            .task(id: Follow(playing: player.state == .playing, rows: rows)) { await follow(rows, scroll) }
        }
    }

    /// While the sound plays: the row it has entered is brought into view, looked for a few times a second (the player
    /// reports no position), and with each look VoiceOver's words for the sound's place are made true. The musician
    /// who scrolled the sound's row out of view keeps their place: the following is off until the row shows again or
    /// «Вернуться к игре» is pressed. Ends with the playing.
    private func follow(_ rows: RecordingWaveRows, _ scroll: ScrollViewProxy) async {
        var shown = rows.row(of: player.heard)
        while !Task.isCancelled, player.state == .playing {
            try? await Task.sleep(for: .seconds(RecordingWaveRows.followEvery))
            session.publishChange(forVoiceOver: UIAccessibility.isVoiceOverRunning)
            guard !Task.isCancelled else { return }
            let row = rows.row(of: player.heard)
            following = RecordingWaveRows.follows(following, row: row, entered: row != shown, seen: seen)
            if following, row != shown { scroll.scrollTo(row) }
            shown = row
        }
    }

    // MARK: - One row drawn close

    /// The row drawn close, as tall as B-146 draws it where the room allows (a panel open in portrait leaves less),
    /// else as a row of the whole recording.
    private func close(_ rows: RecordingWaveRows) -> some View {
        ViewThatFits(in: .vertical) {
            closeRow(rows, .close)
            closeRow(rows, .rows)
            ScrollView { closeRow(rows, .rows) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // The room around the row takes the drag as a layer behind the row. A content shape on the row's container is
        // the shape of the element under it for VoiceOver too (`ContentShapeKinds.interaction` is the kind for a touch
        // and for accessibility): the row's element was as tall as the whole wave (walk run 50052373296).
        .background { Color.clear.contentShape(Rectangle()).accessibilityHidden(true) }
        .gesture(
            DragGesture()
                .onChanged { drag in
                    // The finger that draws a segment does not move the row under it.
                    guard session.drawing == nil, let began = dragFrom ?? session.zoom else { return }
                    dragFrom = began
                    session.drag(from: began, by: drag.translation.width)
                }
                .onEnded { _ in
                    dragFrom = nil
                    following = session.soundInView
                }
        )
        .onChange(of: session.moves) { _, _ in if player.state != .playing { following = true } }
        .task(id: player.state == .playing) { await followClose() }
    }

    private func closeRow(_ rows: RecordingWaveRows, _ look: PolkaRecordingRow.Look) -> some View {
        PolkaRecordingRow(session: session, rows: rows, row: 0, look: look)
            .padding(.horizontal, PolkaRecordingWave.margin)
            .padding(.top, PolkaRecordingWave.headroom)
            .padding(.bottom, PolkaSpace.lg)
    }

    /// While the sound plays over the row drawn close: the row pages on when the sound leaves it; under the finger
    /// that moves it nothing follows, and moved away by the musician it stays until the sound is in it again or
    /// «Вернуться к игре» is pressed (`RecordingWaveZoom.follows`).
    private func followClose() async {
        while !Task.isCancelled, player.state == .playing {
            try? await Task.sleep(for: .seconds(RecordingWaveRows.followEvery))
            session.publishChange(forVoiceOver: UIAccessibility.isVoiceOverRunning)
            guard !Task.isCancelled else { return }
            guard let follows = RecordingWaveZoom.follows(following, dragged: dragFrom != nil, inView: session.soundInView) else { continue }
            following = follows
            if follows { session.followSound() }
        }
    }

    // MARK: - Over and under the wave

    /// Two fingers over the wave stretch it or bring more of the recording in, as the buttons do in steps.
    private var pinch: some Gesture {
        MagnifyGesture()
            .onChanged { fingers in
                let began = pinchFrom ?? session.zoom?.secondWidth ?? PolkaRecordingSession.scales.whole
                pinchFrom = began
                session.pinch(from: began, by: fingers.magnification)
            }
            .onEnded { _ in
                pinchFrom = nil
                session.endPinch()
                session.announceZoom()
            }
    }

    /// «Вернуться к игре» (the notes' B-66): the wave goes back to the playing sound and follows it again.
    private var backToPlay: some View {
        Button {
            session.followSound()
            following = true
        } label: {
            HStack(spacing: PolkaSpace.sm) {
                PolkaIcon(.down)
                Text(session.text["polkaPiece.backToPlay"])
            }
        }
        .buttonStyle(.polka(.main))
        .accessibilityIdentifier("ml-recording-back-to-play")
    }

    @ViewBuilder private var hint: some View {
        if let hint = session.hint {
            HStack(alignment: .top, spacing: PolkaSpace.sm) {
                PolkaIcon(.info)
                Text(hint).polkaText(PolkaType.body)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(PolkaColor.textMuted)
            .padding(.horizontal, PolkaRecordingWave.margin)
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

/// One row of the wave (canvas B-145, B-146): its bars about a thin line, those heard so far in `ink` and the rest in
/// `control-border` (kit rules, «Итоги проверки»); the segment, tinted `band` between its `edge` lines once it has both
/// ends and hatched from its start to the sound while its end is open; the sound's line with its time over it; the time
/// written under the row; over it the flags of the saved segments and marks that start in it (PolkaRecordingFlags). A
/// touch puts the sound there; a finger held and then moved along it draws the segment. The one row drawn close is
/// taller, its bars wider, and its segment has a brass handle on each edge to drag (PolkaRecordingHandle). For
/// VoiceOver the row is one element, «Запись с 0:00 по 0:40», that says where
/// the sound is, moves it a step by a swipe up or down and takes it to the row's start.
struct PolkaRecordingRow: View {
    /// How tall a row is and how its bars stand: a row of the whole recording (B-145) or the one drawn close (B-146).
    struct Look: Equatable {
        let height: CGFloat
        let barStep: CGFloat
        let barWidth: CGFloat

        static let rows = Look(height: PolkaMeasure.waveRowHeight, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)
        static let close = Look(height: PolkaMeasure.waveCloseHeight, barStep: PolkaMeasure.waveCloseBarStep, barWidth: PolkaMeasure.waveCloseBarWidth)
    }

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int
    var look = Look.rows

    /// The segment's tint and the sound's line reach past the bars, above and below (B-145: by 12 and by 16).
    private var tintHeight: CGFloat { look.height + PolkaSpace.md * 2 }
    private var lineHeight: CGFloat { look.height + PolkaSpace.lg * 2 }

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
                    PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: false, look: look).equatable()
                }
                PolkaRecordingFollowing(session: session) { heard in
                    ZStack(alignment: .leading) { sound(heard) }
                }
                if rows.close, session.wholeSegment != nil {
                    PolkaRecordingHandle(session: session, rows: rows, edge: .start, height: tintHeight)
                    PolkaRecordingHandle(session: session, rows: rows, edge: .end, height: tintHeight)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: look.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { touch in session.place(at: rows.moment(at: touch.location.x, in: row)) })
            .onHoldThenDrag(draw)
            labels(held)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaRecording.row", time(held.lowerBound), time(held.upperBound)))
        .accessibilityValue(text.format("polkaRecording.position", SourceLayers.duration(player.heard), SourceLayers.duration(player.length)))
        .accessibilityHint(text["polkaRecording.row.hint"])
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAdjustableAction { direction in session.step(later: direction == .increment) }
        .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.place(at: held.lowerBound) }
        // Over the row and outside its one element: each flag is a button of its own.
        .overlay(alignment: .topLeading) { PolkaRecordingFlags(session: session, rows: rows, row: row, height: look.height) }
    }

    /// A finger held on the row and moved along it draws the segment (brief 4.13.10), within this row's stretch
    /// (E-recsaved-8); what «Отсюда» and «Досюда» do with buttons.
    private func draw(_ phase: HoldThenDrag.Phase, _ place: CGPoint) {
        let moment = rows.moment(at: place.x, in: row)
        switch phase {
        case .began: session.beginDraw(at: moment)
        case .moved: session.draw(to: moment)
        case .ended: session.endDraw()
        case .cancelled: session.endDraw(cancelled: true)
        }
    }

    /// A moment as the row writes it: a round second as m:ss, one between two seconds (the row drawn close) to the tenth.
    private func time(_ moment: Int) -> String {
        moment.isMultiple(of: RecordingWaveRows.second) ? SourceLayers.duration(moment) : session.exact(moment)
    }

    /// The segment in this row: tinted between its ends once it has both, and its edges where they stand here.
    @ViewBuilder private var segment: some View {
        if let whole = session.wholeSegment, let span = rows.span(of: whole, in: row) {
            RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.band)
                .frame(width: span.upperBound - span.lowerBound, height: tintHeight)
                .offset(x: span.lowerBound)
        }
        if let start = session.moment(of: .start) { edge(at: start) }
        if let end = session.moment(of: .end) { edge(at: end) }
    }

    @ViewBuilder
    private func edge(at moment: Int) -> some View {
        if rows.holds(moment, in: row) {
            Rectangle().fill(PolkaColor.edge)
                .frame(width: PolkaMeasure.placeEdge, height: tintHeight)
                .offset(x: rows.x(of: moment, in: row) - PolkaMeasure.placeEdge / 2)
        }
    }

    /// What moves with the sound in this row: the bars heard so far, the hatching of a segment whose end is open, from
    /// its start to the sound, and in the row the sound is in its line and its time.
    @ViewBuilder
    private func sound(_ heard: Int) -> some View {
        let at = rows.x(of: heard, in: row)
        if let wave = session.wave {
            PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: true, look: look).equatable()
                .mask(alignment: .leading) { Rectangle().frame(width: at) }
        }
        if let segment = player.segment, segment.end == nil, heard > segment.start,
           let span = rows.span(of: segment.start..<heard, in: row) {
            PolkaRecordingStripes().fill(PolkaColor.band)
                .frame(width: span.upperBound - span.lowerBound, height: tintHeight)
                .clipped()
                .offset(x: span.lowerBound)
        }
        if rows.holds(heard, in: row) {
            Rectangle().fill(PolkaColor.ink)
                .frame(width: PolkaMeasure.soundLine, height: lineHeight)
                .offset(x: at - PolkaMeasure.soundLine / 2)
            Text(SourceLayers.duration(heard))
                .polkaText(PolkaType.appLabel).monospacedDigit()
                .foregroundStyle(PolkaColor.paper)
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minWidth: PolkaMeasure.waveFlagWidth, minHeight: PolkaMeasure.waveFlagHeight)
                .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                .fixedSize()
                .frame(width: 0)
                .offset(x: at, y: -(lineHeight + PolkaMeasure.waveFlagHeight) / 2)
        }
    }

    /// The time under the row, each where its moment stands; the row's end is written up to it, the rest from theirs.
    private func labels(_ held: Range<Int>) -> some View {
        ZStack(alignment: .leading) {
            ForEach(rows.labels(of: row), id: \.self) { moment in
                Text(time(moment))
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
    let look: PolkaRecordingRow.Look

    var body: some View {
        let columns = Int(rows.width / look.barStep)
        let from = rows.range(of: row).lowerBound
        let heights = wave.columns(columns, from: from, to: from + rows.rowLength).prefix(rows.bars(in: row, of: columns))
        PolkaRecordingBarsShape(heights: Array(heights), look: look).fill(heard ? PolkaColor.ink : PolkaColor.controlBorder)
    }
}

/// The bars of a row about its middle (canvas B-145: 2.48 wide, 4 apart, round ends; B-146: 3.72 wide, 6 apart): each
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
