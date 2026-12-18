import SwiftUI

/// What a row of a sound's wave draws about its bars, in a recording's row (PolkaRecordingRow, canvas B-145, B-146,
/// R-01) and in a video's (PolkaVideoSoundWave, B-152): the video's stretch tinted `band` between its `edge` lines with
/// the sound's `ink` line and its time in a flag over it; the recording's segment as a place in the notes, its handles
/// and its red cursor; and the times written under the row, both. Each stands at its place in points from the row's
/// left, in a ZStack aligned to its leading edge.
struct PolkaWaveTint: View {
    let span: Range<Double>
    let height: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.band)
            .frame(width: span.upperBound - span.lowerBound, height: height)
            .offset(x: span.lowerBound)
    }
}

/// An edge of the stretch: a line as tall as the tint.
struct PolkaWaveEdge: View {
    let x: Double
    let height: CGFloat

    var body: some View {
        Rectangle().fill(PolkaColor.edge)
            .frame(width: PolkaMeasure.placeEdge, height: height)
            .offset(x: x - PolkaMeasure.placeEdge / 2)
    }
}

/// Where the sound is: its line, taller than the tint, and its time in an `ink` flag over the line.
struct PolkaWaveSoundLine: View {
    let heard: Int
    let x: Double
    let height: CGFloat

    var body: some View {
        ZStack(alignment: .leading) {
            Rectangle().fill(PolkaColor.ink)
                .frame(width: PolkaMeasure.soundLine, height: height)
                .offset(x: x - PolkaMeasure.soundLine / 2)
            Text(SourceLayers.duration(heard))
                .polkaText(PolkaType.appLabel).monospacedDigit()
                .foregroundStyle(PolkaColor.paper)
                .padding(.horizontal, PolkaSpace.sm)
                .frame(minWidth: PolkaMeasure.waveFlagWidth, minHeight: PolkaMeasure.waveFlagHeight)
                .background(PolkaColor.ink, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                .fixedSize()
                .frame(width: 0)
                .offset(x: x, y: -(height + PolkaMeasure.waveFlagHeight) / 2)
        }
    }
}

/// The recording's segment in a row as a place in the notes (kit rules, «Запись: отрезок, курсор, скорость», 18.12;
/// canvas R-01): the `band` fill with the `edge` corner brackets where it starts and ends in the row (`opens`,
/// `closes`); dashed with no fill, the segment a new one being drawn replaces (R-02).
struct PolkaWavePlace: View {
    let span: Range<Double>
    let height: CGFloat
    var opens = true
    var closes = true
    var replaced = false

    var body: some View {
        let width = span.upperBound - span.lowerBound
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        ZStack {
            if replaced {
                shape.strokeBorder(PolkaColor.edge, style: StrokeStyle(lineWidth: PolkaSize.lineWidth, dash: [PolkaSpace.xs, PolkaSpace.xs]))
            } else {
                shape.fill(PolkaColor.band)
                PolkaWaveBrackets(opens: opens, closes: closes)
                    .stroke(PolkaColor.edge, style: StrokeStyle(lineWidth: PolkaMeasure.placeBracketWidth, lineCap: .round, lineJoin: .round))
            }
        }
        .frame(width: width, height: height)
        .offset(x: span.lowerBound)
    }
}

/// The corner brackets of a place: at its left corners where it opens, at its right where it closes.
struct PolkaWaveBrackets: Shape {
    let opens: Bool
    let closes: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let arm = min(PolkaMeasure.placeBracket, rect.width / 2)
        for (open, x, toward) in [(opens, rect.minX, arm), (closes, rect.maxX, -arm)] where open {
            path.move(to: CGPoint(x: x + toward, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.minY + arm))
            path.move(to: CGPoint(x: x + toward, y: rect.maxY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY - arm))
        }
        return path
    }
}

/// An edge's handle under the segment (R-01): a `paper` ring in an `edge` frame, in a touch target of 44. Only drawn:
/// the wave's one gesture takes it (`RecordingWaveTouch`).
struct PolkaWaveRing: View {
    var body: some View {
        Circle().fill(PolkaColor.paper)
            .overlay { Circle().strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.placeRingBorder) }
            .frame(width: PolkaMeasure.placeRing, height: PolkaMeasure.placeRing)
            .frame(width: PolkaSize.touchMin, height: PolkaSize.touchMin)
    }
}

/// The recording's cursor (R-01, R-04): the notes' red line, `height` tall, with a knob of 20 on top; dragged, it is
/// thicker and says its time and that the sound follows the finger (`told`).
struct PolkaWaveCursor: View {
    let x: Double
    let height: CGFloat
    var told: String?

    var body: some View {
        let width = told == nil ? PolkaMeasure.soundLine : PolkaMeasure.playheadLineDragged
        let top = -height / 2
        ZStack(alignment: .leading) {
            Rectangle().fill(PolkaColor.playhead)
                .frame(width: width, height: height)
                .offset(x: x - width / 2)
            Circle().fill(PolkaColor.playhead)
                .overlay { Circle().strokeBorder(PolkaColor.paper, lineWidth: PolkaMeasure.playheadKnobBorder) }
                .frame(width: PolkaMeasure.playheadKnob, height: PolkaMeasure.playheadKnob)
                .offset(x: x - PolkaMeasure.playheadKnob / 2, y: top)
            if let told {
                Text(told)
                    .polkaText(PolkaType.appLabel).monospacedDigit()
                    .foregroundStyle(PolkaColor.paper)
                    .padding(.horizontal, PolkaSpace.sm)
                    .frame(minHeight: PolkaMeasure.waveFlagHeight)
                    .background(PolkaColor.playhead, in: RoundedRectangle(cornerRadius: PolkaRadius.sm))
                    .fixedSize()
                    .offset(x: x + PolkaMeasure.playheadKnob / 2 + PolkaSpace.sm, y: top)
            }
        }
    }
}

/// The time under a row, each where its moment stands (`RecordingWaveRows.labels`); the row's end is written up to
/// it, the rest from theirs. A time that what the segment draws over the times would cover (`covered`: its handles'
/// rings, its brackets) is not written, so the times never stand under them half hidden (E-recscreen-30).
struct PolkaWaveLabels: View {
    let rows: RecordingWaveRows
    let row: Int
    let text: UIText
    var covered: [ClosedRange<Double>] = []
    /// Each time's width as last laid out, by its moment.
    @State private var widths: [Int: Double] = [:]

    var body: some View {
        let held = rows.range(of: row)
        ZStack(alignment: .leading) {
            ForEach(rows.labels(of: row), id: \.self) { moment in
                let trailing = moment > held.lowerBound && moment == held.upperBound
                let x = rows.x(of: moment, in: row)
                Text(Self.time(moment, text))
                    .polkaText(PolkaType.caption).monospacedDigit()
                    .foregroundStyle(PolkaColor.textMuted)
                    .fixedSize()
                    .onGeometryChange(for: Double.self) { Double($0.size.width) } action: { widths[moment] = $0 }
                    .opacity(RecordingWaveRows.clear(of: covered, from: x, width: widths[moment] ?? 0, trailing: trailing) ? 1 : 0)
                    .frame(width: 0, alignment: trailing ? .trailing : .leading)
                    .offset(x: x)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A moment as a wave writes it: a round second as m:ss, one between two seconds to the tenth.
    static func time(_ moment: Int, _ text: UIText) -> String {
        moment.isMultiple(of: RecordingWaveRows.second) ? SourceLayers.duration(moment) : exact(moment, text)
    }

    /// A moment to the tenth of a second, «0:12,4» (B-146).
    static func exact(_ moment: Int, _ text: UIText) -> String {
        text.format("polkaRecording.exact", SourceLayers.duration(moment), String(RecordingSegment.tenth(of: moment)))
    }
}
