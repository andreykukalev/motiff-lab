import SwiftUI

/// The recording's wave (canvas B-145, B-146, B-118; brief 4.13.10): over it the line that says how much of the
/// recording is on the screen, with the buttons that stretch it (PolkaRecordingZoomLine); the whole recording in rows
/// one under another, a second as wide in each (`RecordingWaveRows`), in one scroll, or, drawn close, one tall row that
/// shows a stretch of it (`RecordingWaveZoom`), with the cards of the segment's edges under it (PolkaRecordingEdges);
/// last, always in view, the line that says what stands in the way of the sound or what the next step is
/// (`PolkaRecordingSession.hint`). A touch puts the cursor there; a finger along the rows draws a segment or drags the
/// cursor or an edge (PolkaRecordingTouches); two fingers stretch the wave; a finger beside the row drawn close moves it. The wave follows the playing sound while the sound is in view: once the musician has moved
/// the wave away from it, the wave stays and «Вернуться к игре» stands over its foot (as the notes', B-66). What the
/// screen tells stands on the strip under it (PolkaRecordingTells). Until the recording's length
/// is known (its sound still being opened, or not to be had) there is no wave, only the line.
struct PolkaRecordingWaveView: View {
    @ObservedObject var session: PolkaRecordingSession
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
            .overlay(alignment: .bottom) {
                if player.state == .playing, !following {
                    // Over the open strip, which lies on the content's foot.
                    backToPlay.padding(.bottom, PolkaSpace.sm + (session.strip.isOpen ? PolkaSize.strip - PolkaSize.stripRest : 0)).polkaCatches()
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
                                // The strip's window: the rows in view as a stretch of the recording.
                                session.sawRows(seen.min().flatMap { first in
                                    seen.max().map { rows.range(of: first).lowerBound..<rows.range(of: $0).upperBound }
                                })
                            }
                            .id(row)
                    }
                }
                .padding(.horizontal, PolkaRecordingWave.margin)
                .padding(.top, PolkaRecordingWave.headroom)
                .padding(.bottom, PolkaSpace.xxl)
                .modifier(PolkaRecordingTouches(session: session, rows: rows))
            }
            // The row of the sound is brought into view after any change, but not from under the musician who
            // scrolled away from the playing sound.
            .onChange(of: session.moves) { _, _ in
                if player.state != .playing { following = true }
                if following { scroll.scrollTo(rows.row(of: player.heard)) }
            }
            .onChange(of: following) { _, now in if now { scroll.scrollTo(rows.row(of: player.heard)) } }
            // A touch of the open strip's track: that moment's row comes into view; the cursor stays.
            .onChange(of: session.wanted) { _, moment in if let moment { scroll.scrollTo(rows.row(of: moment)) } }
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
        // The room around the row takes the drag that moves it, as a layer behind the row: on the row a finger draws or
        // moves the cursor or an edge (PolkaRecordingTouches). A content shape on the row's container is the shape of
        // the element under it for VoiceOver too (`ContentShapeKinds.interaction` is the kind for a touch and for
        // accessibility): the row's element was as tall as the whole wave (walk run 50052373296).
        .background {
            Color.clear.contentShape(Rectangle()).accessibilityHidden(true)
                .gesture(
                    DragGesture()
                        .onChanged { drag in
                            // Not dead (polish 18.12): only a second finger reaches this layer while the first draws on
                            // the row, until the pinch takes both back (E-reccursor-13); it must not move the row meanwhile.
                            guard session.drawing == nil, let began = dragFrom ?? session.zoom else { return }
                            dragFrom = began
                            session.drag(from: began, by: drag.translation.width)
                        }
                        .onEnded { _ in
                            dragFrom = nil
                            following = session.soundInView
                        }
                )
        }
        .onChange(of: session.moves) { _, _ in if player.state != .playing { following = true } }
        .task(id: player.state == .playing) { await followClose() }
    }

    private func closeRow(_ rows: RecordingWaveRows, _ look: PolkaRecordingRow.Look) -> some View {
        PolkaRecordingRow(session: session, rows: rows, row: 0, look: look)
            .padding(.horizontal, PolkaRecordingWave.margin)
            .padding(.top, PolkaRecordingWave.headroom)
            .padding(.bottom, PolkaSpace.lg)
            .modifier(PolkaRecordingTouches(session: session, rows: rows))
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
/// player publishes no position, so nothing else on the screen is drawn again as the sound moves. Under the library the screen
/// is disabled (PolkaLibraryRoot) and no frame is drawn, though the sound goes on.
struct PolkaRecordingFollowing<Content: View>: View {
    @ObservedObject var session: PolkaRecordingSession
    @Environment(\.isEnabled) private var enabled
    @ViewBuilder let content: (_ heard: Int) -> Content

    var body: some View {
        TimelineView(.animation(paused: session.player.state != .playing || !enabled)) { frame in
            content(session.heard(at: frame.date))
        }
    }
}

/// One row of the wave (canvas B-145, B-146, R-01): its bars about a thin line, those heard so far in `ink` and the rest
/// in `control-border` (kit rules, «Итоги проверки»); the segment as a place in the notes (`band` with corner
/// brackets, kit rules, «Запись: отрезок, курсор, скорость»), growing behind the cursor while its end is open (R-06) and
/// the one it replaces dashed while a new one is drawn (R-02); the red cursor with its knob, which says its time while
/// it is dragged (R-04); the time written under the row (PolkaWaveMarks.swift); over it the flags of the saved segments
/// and marks that start in it (PolkaRecordingFlags) and the handles under the segment's edges. A touch puts the cursor
/// there; what a finger moved along it does is the wave's one gesture's (PolkaRecordingTouches), told where the row's
/// bars lie (`PolkaRecordingBarsKey`). The one row drawn close is taller and its bars wider. For VoiceOver the row is
/// one element, «Запись с 0:00 по 0:40», that says where the cursor is, moves it a tenth of a second by a swipe up or
/// down and takes it to the row's start; each handle is an element of its own that moves its edge a tenth.
struct PolkaRecordingRow: View {
    /// How tall a row is and how its bars stand: a row of the whole recording (B-145) or the one drawn close (B-146).
    struct Look: Equatable {
        let height: CGFloat
        let barStep: CGFloat
        let barWidth: CGFloat

        static let rows = Look(height: PolkaMeasure.waveRowHeight, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)
        static let close = Look(height: PolkaMeasure.waveCloseHeight, barStep: PolkaMeasure.waveCloseBarStep, barWidth: PolkaMeasure.waveCloseBarWidth)
        /// The thin line of the whole recording's wave in the strip (R-01; PolkaRecordingStrip).
        static let strip = Look(height: PolkaSpace.sm, barStep: PolkaMeasure.stripWaveStep, barWidth: PolkaMeasure.stripWaveBar)

        /// The segment's tint and the cursor reach past the bars, above and below (B-145: by 12 and by 16).
        var tintHeight: CGFloat { height + PolkaSpace.md * 2 }
        var lineHeight: CGFloat { height + PolkaSpace.lg * 2 }
    }

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int
    var look = Look.rows

    private var player: RecordingPlayer { session.player }
    private var text: UIText { session.text }

    var body: some View {
        let held = rows.range(of: row)
        // The flags over the row and outside its one element: each flag is a button of its own, each handle an element.
        VStack(alignment: .leading, spacing: 0) {
            PolkaRecordingFlags(session: session, rows: rows, row: row)
            element(held)
        }
    }

    /// The row's one element for VoiceOver: its bars with what is drawn over them and the time under them, the handles
    /// over it.
    private func element(_ held: Range<Int>) -> some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            ZStack(alignment: .leading) {
                segment
                if session.segmentOpen {
                    PolkaRecordingFollowing(session: session) { heard in
                        ZStack(alignment: .leading) { grown(heard) }
                    }
                }
                Rectangle().fill(PolkaColor.controlBorder)
                    .frame(width: rows.x(of: held.upperBound, in: row), height: PolkaSize.lineWidth)
                if let wave = session.wave {
                    PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: false, look: look).equatable()
                }
                PolkaRecordingFlagLines(session: session, rows: rows, row: row, height: look.height)
                PolkaRecordingFollowing(session: session) { heard in
                    ZStack(alignment: .leading) { sound(heard) }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: look.height)
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture().onEnded { touch in session.place(at: rows.moment(at: touch.location.x, in: row)) })
            .polkaListTouch { place in session.place(at: rows.moment(at: place.x, in: row)) }
            .modifier(PolkaRecordingRowReach(session: session, rows: rows, row: row))
            PolkaWaveLabels(rows: rows, row: row, text: text, covered: covered)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.format("polkaRecording.row", PolkaWaveLabels.time(held.lowerBound, text), PolkaWaveLabels.time(held.upperBound, text)))
        .accessibilityValue(text.format("polkaRecording.position", session.exact(player.heard), SourceLayers.duration(player.length)))
        .accessibilityHint(text["polkaRecording.row.hint"])
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAdjustableAction { direction in session.step(later: direction == .increment) }
        .accessibilityAction(named: text["polkaPiece.bar.soundHere"]) { session.place(at: held.lowerBound) }
        .overlay(alignment: .topLeading) { handles }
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
        if let start = session.moment(of: .start), let grown = session.grown(at: heard) { place(grown, start: start) }
    }

    /// What moves with the sound in this row: the bars heard so far, and in the row the cursor is in the cursor.
    @ViewBuilder
    private func sound(_ heard: Int) -> some View {
        let at = rows.x(of: heard, in: row)
        if let wave = session.wave {
            PolkaRecordingBars(wave: wave, rows: rows, row: row, heard: true, look: look).equatable()
                .mask(alignment: .leading) { Rectangle().frame(width: at) }
        }
        if rows.holds(heard, in: row) {
            let dragged = session.drawing.map { $0.drew && $0.taken == .cursor } ?? false
            PolkaWaveCursor(x: at, height: look.lineHeight,
                            told: dragged ? text.format("polkaRecording.cursor.follows", session.exact(heard)) : nil)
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
    /// VoiceOver each is «Начало отрезка» or «Конец отрезка» with its time, a swipe up or down moving it a tenth. In the
    /// row drawn close the edges' cards under the wave are VoiceOver's (PolkaRecordingEdges).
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
        if let x, let moment = session.moment(of: edge) {
            PolkaWaveRing()
                .offset(x: x - PolkaSize.touchMin / 2, y: (look.height + look.tintHeight - PolkaSize.touchMin) / 2)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel(text[edge == .start ? "polkaRecording.edge.start" : "polkaRecording.edge.end"])
                .accessibilityValue(session.exact(moment))
                .accessibilityAdjustableAction { direction in session.nudge(edge, later: direction == .increment) }
                .accessibilityHidden(rows.close)
        }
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
