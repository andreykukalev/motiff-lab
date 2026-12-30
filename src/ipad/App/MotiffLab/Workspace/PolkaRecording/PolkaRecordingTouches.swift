import SwiftUI

/// The recording wave's one gesture (kit rules, «Запись: отрезок, курсор, скорость», 18.12; canvas R-02 to R-04): a
/// finger or the Pencil moved along the rows takes what `RecordingWaveTouch` says where
/// it went down and hands it to the session (PolkaRecordingTouch.swift) as it moves, from row to row; a first movement
/// up or down scrolls (`DragAlong`), but from an edge's ring or the cursor's knob. While an edge is dragged the loupe stands over the finger (R-03). The rows tell
/// where their bars are laid out (`PolkaRecordingBarsKey`), in this view's space. Only the gesture's glue and the
/// loupe's place: what a touch does is the session's.
struct PolkaRecordingTouches: ViewModifier {
    /// The space the rows tell their bars in and the finger is told in.
    static let space = "ml-recording-rows"

    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    @State private var bars: [Int: CGRect] = [:]
    /// Where the finger went down and where it is now; nil with none.
    @State private var from: CGPoint?
    @State private var finger: CGPoint?
    @State private var hand = Hand()

    /// Whether the last touch to begin is a finger's, which the gesture does not tell. No state of the view's: nothing is
    /// drawn by it.
    private final class Hand {
        var finger = true
    }

    func body(content: Content) -> some View {
        content
            .coordinateSpace(.named(Self.space))
            .onPreferenceChange(PolkaRecordingBarsKey.self) { bars = $0 }
            .onDragAlong(takes: takes, touch)
            .background(TouchesBegan { [hand] _, type in hand.finger = type == .direct }.accessibilityHidden(true))
            .overlay(alignment: .topLeading) {
                GeometryReader { proxy in loupe(in: proxy.size) }.allowsHitTesting(false)
            }
    }

    /// A finger that came down on an edge's ring or the cursor's knob drags it whichever way it first moves.
    private func takes(_ point: CGPoint) -> Bool {
        guard session.sound == .ready, let at = place(point), let bars = bars[at.row] else { return false }
        let ring = bars.maxY...(bars.maxY + PolkaSpace.md + PolkaSize.touchMin / 2)
        switch session.taken(at: at.x, over: at.over, in: at.row, of: rows) {
        case .cursor: return at.over && point.y >= bars.minY - PolkaRecordingRowReach.knob
        case .edge: return ring.contains(point.y)
        case .draw: return false
        }
    }

    private func touch(_ phase: DragAlong.Phase, _ point: CGPoint) {
        switch phase {
        case .began:
            guard let at = place(point) else { return }
            from = point
            finger = point
            session.beginDraw(session.taken(at: at.x, over: at.over, in: at.row, of: rows), at: at.moment, finger: hand.finger)
        case .moved:
            guard let from, let at = place(point) else { return }
            finger = point
            session.draw(to: at.moment, moved: hypot(point.x - from.x, point.y - from.y))
        case .ended, .cancelled:
            from = nil
            finger = nil
            session.endDraw(cancelled: phase == .cancelled)
        }
    }

    /// The row a place in this space falls in, the place's points from that row's left, whether it is over its bars, and
    /// the moment there.
    private func place(_ point: CGPoint) -> (row: Int, x: Double, over: Bool, moment: Int)? {
        let laid = bars.mapValues { Double($0.minY)...Double($0.maxY) }
        guard let row = RecordingWaveTouch.row(at: point.y, bars: laid), let frame = bars[row] else { return nil }
        let x = Double(point.x - frame.minX)
        return (row, x, point.y < frame.minY, rows.moment(at: x, in: row))
    }

    /// The loupe over the finger while an edge is dragged, within the wave's width; under the finger where there is no
    /// room over it (E-reccursor-7).
    @ViewBuilder
    private func loupe(in size: CGSize) -> some View {
        if let finger, let drawn = session.drawing, drawn.drew, case .edge(let edge) = drawn.taken {
            let width = PolkaMeasure.waveLoupeWidth
            let above = finger.y - PolkaSize.touchMin - PolkaMeasure.waveLoupeHeight
            PolkaRecordingLoupe(session: session, edge: edge)
                .offset(x: min(max(0, finger.x - width / 2), max(0, size.width - width)),
                        y: above >= 0 ? above : finger.y + PolkaSize.touchMin)
        }
    }
}

/// Where each row's bars are laid out, by row, in the space of `PolkaRecordingTouches`.
struct PolkaRecordingBarsKey: PreferenceKey {
    static let defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue()) { $1 }
    }
}

/// What the wave's one gesture finds of a row: where its bars are laid out, and the knob on the cursor's top, taken as the
/// line is (#1388): a touch target wide, over the bars as high as it stands.
struct PolkaRecordingRowReach: ViewModifier {
    /// How high the knob is taken over the bars.
    static let knob = PolkaSpace.lg + PolkaMeasure.playheadKnob / 2 + PolkaSpace.xs

    let session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let row: Int

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topLeading) {
                PolkaRecordingFollowing(session: session) { heard in
                    if rows.holds(heard, in: row) { knob(at: rows.x(of: heard, in: row)) }
                }
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: PolkaRecordingBarsKey.self, value: [row: proxy.frame(in: .named(PolkaRecordingTouches.space))])
                }
            }
    }

    private func knob(at x: Double) -> some View {
        Color.clear.contentShape(Rectangle())
            .frame(width: PolkaSize.touchMin, height: Self.knob)
            .offset(x: x - PolkaSize.touchMin / 2, y: -Self.knob)
    }
}

/// The loupe over the finger that drags an edge (kit rules, 18.12; canvas R-03): 360×160 on `paper` in an `ink` frame,
/// the wave large about the edge (a second `wave-loupe-second` wide) with the segment's fill, the edge's line and the
/// second that goes round underlined in red, and under it the edge's time to the tenth and what sounds: «Конец 1:06,3 ·
/// звучит последняя секунда». Only drawn: VoiceOver moves an edge by its handle, a tenth at a time.
struct PolkaRecordingLoupe: View {
    @ObservedObject var session: PolkaRecordingSession
    let edge: RecordingSegment.Edge

    var body: some View {
        if let whole = session.wholeSegment, let moment = session.moment(of: edge) {
            let width = PolkaMeasure.waveLoupeWidth
            let height = PolkaMeasure.waveLoupeHeight - PolkaSize.touchMin
            let rows = RecordingWaveRows(length: session.player.length, width: width, secondWidth: PolkaMeasure.waveLoupeSecond, about: moment)
            let look = PolkaRecordingRow.Look(height: height - PolkaSpace.md * 2, barStep: PolkaMeasure.waveBarStep, barWidth: PolkaMeasure.waveBarWidth)
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
            VStack(spacing: 0) {
                ZStack(alignment: .leading) {
                    if let span = rows.span(of: whole, in: 0) { PolkaWavePlace(span: span, height: look.tintHeight, opens: false, closes: false) }
                    Rectangle().fill(PolkaColor.controlBorder).frame(width: width, height: PolkaSize.lineWidth)
                    if let wave = session.wave { PolkaRecordingBars(wave: wave, rows: rows, row: 0, lit: true, look: look).equatable() }
                    if let second = rows.span(of: RecordingScrub.edgeSecond(at: edge, of: whole), in: 0) {
                        Capsule().fill(PolkaColor.playhead)
                            .frame(width: second.upperBound - second.lowerBound, height: PolkaMeasure.placeBracketWidth)
                            .offset(x: second.lowerBound, y: look.tintHeight / 2)
                    }
                    PolkaWaveEdge(x: rows.x(of: moment, in: 0), height: look.tintHeight)
                }
                .frame(width: width, height: height)
                .clipped()
                caption(moment)
            }
            .background(PolkaColor.paper)
            .clipShape(shape)
            .overlay { shape.strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.controlBorderWidth) }
            .polkaShadow(PolkaShadow.popover)
            .accessibilityHidden(true)
        }
    }

    private func caption(_ moment: Int) -> some View {
        let text = session.text
        let start = edge == .start
        return HStack(spacing: PolkaSpace.sm) {
            Text(text.format(start ? "polkaRecording.loupe.start" : "polkaRecording.loupe.end", session.exact(moment)))
                .polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.ink)
            Text(text[start ? "polkaRecording.loupe.first" : "polkaRecording.loupe.last"])
                .polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
        }
        .padding(.horizontal, PolkaSpace.md)
        .frame(width: PolkaMeasure.waveLoupeWidth, height: PolkaSize.touchMin, alignment: .leading)
        .overlay(alignment: .top) { Rectangle().fill(PolkaColor.hair).frame(height: PolkaSize.lineWidth) }
    }
}
