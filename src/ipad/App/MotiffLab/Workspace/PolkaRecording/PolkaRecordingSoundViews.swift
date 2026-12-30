import SwiftUI

/// The dots under a row of the wave, one at the start of each sound that shows (canvas ZV-13, ZV-35): `ink` in the segment and with none,
/// `control-border` outside it, as the bars. The dot of the sound chosen is the cursor's, which stands at its start.
struct PolkaRecordingDots: View, Equatable {
    /// Where the sounds start in the row, in points from its left, and the segment there.
    let starts: [Double]
    let segment: Range<Double>?
    /// Whether there is a segment, in this row or another.
    let chosen: Bool

    init(_ sounds: RecordingHumps, segment: Range<Int>?, rows: RecordingWaveRows, row: Int) {
        starts = sounds.starts(in: rows.range(of: row)).map { rows.x(of: $0.lowerBound, in: row) }
        self.segment = segment.flatMap { rows.span(of: $0, in: row) }
        chosen = segment != nil
    }

    var body: some View {
        Canvas { context, size in
            let dot = PolkaRecordMeasure.dot
            for start in starts {
                let lit = !chosen || segment?.contains(start) == true
                let place = CGRect(x: CGFloat(start), y: (size.height - dot) / 2, width: dot, height: dot)
                context.fill(Path(ellipseIn: place), with: .color(lit ? PolkaColor.ink : PolkaColor.controlBorder))
            }
        }
        // A dot at the row's very start stands half before it.
        .padding(.horizontal, -PolkaRecordMeasure.dot / 2)
        .frame(height: PolkaRecordMeasure.cursorDot)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The sound chosen in a row of the wave (canvas ZV-13): the segment's colour, denser, over the segment's height; one that goes on into the
/// next row goes on there.
struct PolkaRecordingSoundBand: View {
    let span: Range<Double>
    let height: CGFloat

    var body: some View {
        Rectangle().fill(PolkaColor.brass.opacity(PolkaRecordMeasure.soundFill))
            .frame(width: span.upperBound - span.lowerBound, height: height)
            .offset(x: span.lowerBound)
    }
}

/// The label over the sound chosen (canvas ZV-13): the sign of a sound that fades and how long it is, nothing else. Over the sound's start
/// where it goes on into the next row.
struct PolkaRecordingSoundLabel: View {
    let session: PolkaRecordingSession
    @ObservedObject var sounds: PolkaRecordingSounds
    let layout: RecordingWaveLayout

    var body: some View {
        if let sound = sounds.chosen, session.drawing?.drew != true {
            let at = layout.stands(over: sound, width: PolkaRecordMeasure.soundWordWidth, height: PolkaRecordMeasure.soundWordRise)
            HStack(spacing: PolkaRecordMeasure.soundWordGap) {
                PolkaSign(.soundFades, size: CGSize(width: PolkaRecordMeasure.soundWordSign, height: PolkaRecordMeasure.soundWordSign))
                Text(session.length(from: sound.lowerBound, to: sound.upperBound))
                    .polkaText(PolkaType.label.sized(PolkaRecordMeasure.soundWordText)).monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(PolkaBar.leastScale)
            }
            .foregroundStyle(PolkaColor.brassText)
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .frame(width: PolkaRecordMeasure.soundWordWidth, height: PolkaRecordMeasure.soundWordHeight)
            .background(PolkaRecordMeasure.soundWordGround, in: RoundedRectangle(cornerRadius: PolkaRecordMeasure.soundWordRadius))
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(sounds.words(of: sound))
            .accessibilityIdentifier("ml-sound-label")
            .offset(x: at.x, y: at.y)
        }
    }
}

/// The plate «Один звук» over the map (kit rules, «Плашка одного звука»; canvas ZV-13): the sound before, the sound again and again, the
/// sound after, and the cross. In a window narrower than it, its buttons are as narrow as a finger.
struct PolkaRecordingSoundPlate: View {
    let session: PolkaRecordingSession
    @ObservedObject var sounds: PolkaRecordingSounds

    /// What it takes of the wave's foot.
    static let room = PolkaRecordMeasure.soundPlateHeight + PolkaSpace.md

    var body: some View {
        if sounds.open {
            let text = session.text
            let shape = RoundedRectangle(cornerRadius: PolkaRecordMeasure.soundPlateRadius)
            HStack(spacing: PolkaRecordMeasure.soundPlateGap) {
                arrow(later: false)
                PolkaRecordingButton(title: text["polkaRecording.sound.again"], width: PolkaRecordMeasure.soundButton, least: PolkaSize.touchMin,
                                     height: PolkaRecordMeasure.soundButtonHeight, lit: sounds.again, action: sounds.toggleAgain) {
                    PolkaIcon(.soundloop, size: PolkaRecordMeasure.soundAgainWidth)
                }
                .accessibilityIdentifier("ml-sound-again")
                arrow(later: true)
                Rectangle().fill(PolkaColor.controlBorder).frame(width: PolkaSize.lineWidth, height: PolkaSize.touchMin).accessibilityHidden(true)
                Button(action: sounds.close) {
                    PolkaIcon(.x, size: PolkaRecordMeasure.iconLoop)
                        .frame(minWidth: PolkaSize.touchMin, idealWidth: PolkaRecordMeasure.soundCross, maxWidth: PolkaRecordMeasure.soundCross)
                        .frame(height: PolkaRecordMeasure.soundButtonHeight)
                }
                .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRecordMeasure.buttonRadius))
                .padding(.leading, -PolkaSpace.xs)
                .accessibilityLabel(text["polkaRecording.sound.close"])
                .help(text["polkaRecording.sound.close"])
                .accessibilityIdentifier("ml-sound-close")
            }
            .padding(.leading, PolkaRecordMeasure.soundPlateGap)
            .padding(.trailing, PolkaSpace.xs)
            .frame(maxWidth: PolkaRecordMeasure.soundPlate)
            .frame(height: PolkaRecordMeasure.soundPlateHeight)
            .background { shape.fill(PolkaColor.paper).polkaShadow(PolkaShadow.cue) }
            .overlay { shape.strokeBorder(PolkaColor.controlBorder, lineWidth: PolkaMeasure.controlBorderWidth).allowsHitTesting(false) }
            .padding(.bottom, PolkaSpace.md)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["polkaRecording.sound"])
            .accessibilityIdentifier("ml-sound-plate")
        }
    }

    private func arrow(later: Bool) -> some View {
        let waits = sounds.neighbour(later: later) == nil ? session.text[later ? "polkaRecording.sound.last" : "polkaRecording.sound.first"] : nil
        return PolkaRecordingButton(title: session.text[later ? "polkaRecording.sound.next" : "polkaRecording.sound.previous"],
                                    width: PolkaRecordMeasure.soundButton, least: PolkaSize.touchMin, height: PolkaRecordMeasure.soundButtonHeight,
                                    unavailable: waits, action: { sounds.step(later: later) }) {
            PolkaIcon(later ? .skipnext : .skipprev, size: PolkaRecordMeasure.iconStep)
        }
        .accessibilityIdentifier(later ? "ml-sound-next" : "ml-sound-previous")
    }
}
