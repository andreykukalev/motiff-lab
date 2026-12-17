import SwiftUI

/// The measures the parts of the recording's wave share (canvas B-145, B-146).
enum PolkaRecordingWave {
    /// The wave's margin at either side (B-145: 32).
    static let margin = PolkaSpace.lg * 2
    /// The room over the first row for the sound's time, as between two rows.
    static let headroom = PolkaMeasure.waveRowGap + PolkaSpace.lg
    /// The least of the wave a high panel leaves over it in portrait: the line over the wave, one row with the room
    /// over it and the time under it, and the line under the wave.
    static let leastHeight = PolkaSize.control + PolkaSpace.md + headroom + PolkaMeasure.waveRowHeight + PolkaMeasure.waveRowGap + PolkaSize.control
}

/// The line over the wave (canvas B-146): how much of the recording is on the screen and how to stretch it, the two
/// buttons that do, «Показать больше записи» and «Растянуть запись» (what two fingers do, kit rules, «У каждого жеста
/// есть видимая альтернатива кнопкой»), each off with its reason at its end of the scale, and «Вся запись» while the
/// wave is drawn close. The canvas draws a magnifier with a minus and one with a plus; the kit's icons have a minus and
/// a plus.
struct PolkaRecordingZoomLine: View {
    @ObservedObject var session: PolkaRecordingSession

    var body: some View {
        let text = session.text
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.md)
        HStack(spacing: PolkaSpace.sm) {
            Text(session.zoomWords + " " + text["polkaRecording.zoom.how"])
                .polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("ml-recording-zoom")
            HStack(spacing: 0) {
                step(.minus, text["polkaRecording.zoom.farther"], announcing(session.zoomFarther),
                     unavailable: session.zoom == nil ? text["polkaRecording.zoom.isWhole"] : nil)
                Rectangle().fill(PolkaColor.line).frame(width: PolkaSize.lineWidth, height: PolkaSpace.xxxl)
                step(.plus, text["polkaRecording.zoom.closer"], announcing(session.zoomCloser),
                     unavailable: session.canZoomCloser ? nil : text["polkaRecording.zoom.isClosest"])
            }
            .background(PolkaColor.paper, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth) }
            if session.zoom != nil {
                Button(text["polkaRecording.zoom.all"], action: announcing(session.showWhole)).buttonStyle(.polka(.normal))
            }
        }
        .padding(.horizontal, PolkaRecordingWave.margin)
        .padding(.top, PolkaSpace.md)
    }

    /// A button's press: the wave changes, and VoiceOver hears how much of the recording is on the screen now.
    private func announcing(_ change: @escaping () -> Void) -> () -> Void {
        {
            change()
            session.announceZoom()
        }
    }

    private func step(_ icon: PolkaIconName, _ name: String, _ action: @escaping () -> Void, unavailable: String?) -> some View {
        Button(action: action) {
            PolkaIcon(icon, size: PolkaMeasure.iconLarge).frame(width: PolkaSize.control, height: PolkaSize.control)
        }
        .buttonStyle(PolkaPressStyle(surface: .paper, cornerRadius: PolkaRadius.md))
        .polkaUnavailable(unavailable)
        .accessibilityLabel(name)
    }
}

/// The cards of the segment's two edges under the wave drawn close (canvas B-146): «Начало» and «Конец», each with its
/// time to the tenth of a second and «Чуть раньше», «Чуть позже», which move the edge by a tenth (and go on while
/// held); a button whose edge has no room that way is off and says why. For VoiceOver each time is an adjustable
/// element, «Начало отрезка», a swipe up or down moving the edge. Side by side where they fit, else one under another.
struct PolkaRecordingEdges: View {
    @ObservedObject var session: PolkaRecordingSession

    private var text: UIText { session.text }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.lg) {
                card(.start).fixedSize(horizontal: true, vertical: false)
                card(.end).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 0)
                note.frame(maxWidth: PolkaMeasure.waveEdgeHintWidth, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                card(.start)
                card(.end)
                note
            }
        }
        .padding(.horizontal, PolkaRecordingWave.margin)
        .padding(.vertical, PolkaSpace.md)
    }

    private var note: some View {
        Text(text["polkaRecording.edge.note"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
    }

    @ViewBuilder
    private func card(_ edge: RecordingSegment.Edge) -> some View {
        if let moment = session.moment(of: edge) {
            let start = edge == .start
            let name = text[start ? "polkaRecording.edge.start" : "polkaRecording.edge.end"]
            PolkaCard {
                HStack(spacing: PolkaSpace.sm) {
                    VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                        Text(text[start ? "polkaRecording.edge.start.short" : "polkaRecording.edge.end.short"])
                            .polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                        Text(session.exact(moment)).polkaText(PolkaType.tempo).monospacedDigit()
                            .foregroundStyle(PolkaColor.ink)
                    }
                    .frame(minWidth: PolkaMeasure.waveEdgeTimeWidth, alignment: .leading)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(name)
                    .accessibilityValue(session.exact(moment))
                    .accessibilityAdjustableAction { direction in session.nudge(edge, later: direction == .increment) }
                    Spacer(minLength: 0)
                    nudge(edge, name, later: false)
                    nudge(edge, name, later: true)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(start ? "ml-recording-edge-start" : "ml-recording-edge-end")
        }
    }

    private func nudge(_ edge: RecordingSegment.Edge, _ name: String, later: Bool) -> some View {
        let title = text[later ? "polkaRecording.edge.later" : "polkaRecording.edge.earlier"]
        return Button(title) { session.nudge(edge, later: later) }
            .buttonStyle(.polka(.normal))
            .buttonRepeatBehavior(.enabled)
            .polkaUnavailable(session.canNudge(edge, later: later) ? nil : text["polkaRecording.edge.stops"])
            .accessibilityLabel(text.format("polkaRecording.edge.nudge", name, title))
            .accessibilityInputLabels([title])
    }
}

/// A handle on an edge of the segment in the row drawn close (canvas B-146; kit rules, «Выбранное место»: brass handles
/// at its ends): a brass knob on the foot of the edge, taken within a touch target as tall as the tint; a drag moves the edge
/// with the finger, as far as an edge may go. What a drag does, the edge's card does with buttons, and VoiceOver has
/// the card.
struct PolkaRecordingHandle: View {
    @ObservedObject var session: PolkaRecordingSession
    let rows: RecordingWaveRows
    let edge: RecordingSegment.Edge
    /// The height of the segment's tint, which the handle's touch target covers.
    let height: CGFloat
    /// Where the edge stood as the drag began.
    @State private var dragFrom: Int?

    var body: some View {
        if let moment = session.moment(of: edge), rows.holds(moment, in: 0) {
            Circle().fill(PolkaColor.brass)
                .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeKnobBorder) }
                .frame(width: PolkaMeasure.placeKnob, height: PolkaMeasure.placeKnob)
                .frame(width: PolkaSize.touchMin, height: height + PolkaMeasure.placeKnob, alignment: .bottom)
                .contentShape(Rectangle())
                .offset(x: rows.x(of: moment, in: 0) - PolkaSize.touchMin / 2)
                .gesture(
                    DragGesture()
                        .onChanged { drag in
                            let began = dragFrom ?? moment
                            dragFrom = began
                            session.moveEdge(edge, to: began + rows.stretch(of: drag.translation.width))
                        }
                        .onEnded { _ in dragFrom = nil }
                )
                .accessibilityHidden(true)
        }
    }
}
