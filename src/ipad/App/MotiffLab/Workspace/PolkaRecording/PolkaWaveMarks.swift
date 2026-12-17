import SwiftUI

/// What a row of a sound's wave draws about its bars, the same in a recording's row (PolkaRecordingRow, canvas B-145,
/// B-146) and in a video's (PolkaVideoSoundWave, B-152): the stretch tinted `band`, an edge's `edge` line, the sound's
/// `ink` line with its time in a flag over it, and the times written under the row. Each stands at its place in
/// points from the row's left, in a ZStack aligned to its leading edge.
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

/// The time under a row, each where its moment stands (`RecordingWaveRows.labels`); the row's end is written up to
/// it, the rest from theirs.
struct PolkaWaveLabels: View {
    let rows: RecordingWaveRows
    let row: Int
    let text: UIText

    var body: some View {
        let held = rows.range(of: row)
        ZStack(alignment: .leading) {
            ForEach(rows.labels(of: row), id: \.self) { moment in
                Text(Self.time(moment, text))
                    .polkaText(PolkaType.caption).monospacedDigit()
                    .foregroundStyle(PolkaColor.textMuted)
                    .fixedSize()
                    .frame(width: 0, alignment: moment > held.lowerBound && moment == held.upperBound ? .trailing : .leading)
                    .offset(x: rows.x(of: moment, in: row))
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
