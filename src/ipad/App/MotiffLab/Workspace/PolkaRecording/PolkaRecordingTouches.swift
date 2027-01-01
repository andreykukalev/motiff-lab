import SwiftUI

/// The recording wave's one gesture (kit rules, «Запись: отрезок, курсор, скорость», 18.12; canvas R-02 to R-04): a
/// finger or the Pencil moved along the rows takes what `RecordingWaveTouch` says where
/// it went down and hands it to the session (PolkaRecordingTouch.swift) as it moves, from row to row; a first movement
/// up or down scrolls (`DragAlong`), but from an edge's ring or the cursor's knob. Beside a finger that draws the segment stands its
/// length, beside one that leads an edge the edge's time (canvas ZV-06, ZV-07). The rows tell
/// where their bars are laid out (`PolkaRecordingBarsKey`), in this view's space. Only the gesture's glue and the
/// words' place: what a touch does is the session's.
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
    /// How wide the words beside the finger are, as last laid out.
    @State private var wide: CGFloat = 0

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
                GeometryReader { proxy in words(in: proxy.size) }.allowsHitTesting(false).accessibilityHidden(true)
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
            session.beginDraw(session.taken(at: at.x, over: at.over, in: at.row, of: rows), at: at.moment, finger: hand.finger, knob: at.over)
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

    /// The words beside the finger (`fingerWords`), to its right, or to its left where the wave's right edge leaves no room.
    @ViewBuilder
    private func words(in size: CGSize) -> some View {
        if let finger, let words = session.fingerWords {
            let right = finger.x + PolkaRecordMeasure.bubbleGap
            Text(words).polkaText(PolkaType.label.sized(PolkaRecordMeasure.word)).monospacedDigit()
                .foregroundStyle(PolkaColor.onInk)
                .padding(.horizontal, PolkaRecordMeasure.bubbleInset)
                .fixedSize()
                .frame(height: PolkaRecordMeasure.bubble)
                .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRecordMeasure.bubbleRadius))
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { wide = $0 }
                .offset(x: right + wide <= size.width ? right : max(finger.x - PolkaRecordMeasure.bubbleGap - wide, 0),
                        y: finger.y - PolkaRecordMeasure.bubble / 2)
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
