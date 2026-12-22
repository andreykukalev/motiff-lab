import SwiftUI

/// The recording's whole strip (kit rules, «Весь холст в виде «Лист на пюпитре»»: «у записи та же тонкая линия волны с
/// отрезком латунью»; canvas R-01), in the shared PolkaStrip. Thin, the map alone: the whole recording as a thin line
/// of its wave, the segment in the loop as an `edge` line (growing behind the cursor while its end is open), the
/// stretch on the screen and the one red cursor. Open, the same at the same x, taller, the segment as a place; over it
/// one line: the segment's name and ends, the cursor's moment of the recording's length. A touch or a drag on the open
/// track brings that moment of the recording onto the screen and moves neither the cursor nor the segment. Drawn anew
/// with each frame only while the sound plays (PolkaRecordingFollowing); the wave's bars are not made again then.
struct PolkaRecordingStrip: View {
    @ObservedObject var session: PolkaRecordingSession

    var body: some View {
        PolkaRecordingFollowing(session: session) { heard in strip(heard) }
    }

    private func strip(_ heard: Int) -> some View {
        let text = session.text
        let length = session.player.length
        let place = session.placeWords(at: heard)
        let cursor = length > 0 ? text.format("polkaRecording.strip.cursor", session.exact(heard), SourceLayers.duration(length)) : nil
        let line = PolkaStripLine(name: place.flatMap { $0.named ? $0.name : nil }, place: place?.detail, cursor: cursor)
        return PolkaStrip(model: session.strip, name: text["polkaRecording.strip"],
                          value: [place?.spoken, cursor].compactMap { $0 }.joined(separator: ". "),
                          hint: text["polkaPiece.strip.open"], close: text["polkaPiece.strip.close"], line: line,
                          step: { later in session.step(later: later) }) { open in
            GeometryReader { proxy in
                track(heard, open: open, size: proxy.size)
                    .contentShape(Rectangle())
                    .gesture(open ? DragGesture(minimumDistance: 0).onChanged { drag in show(drag.location.x, width: proxy.size.width) } : nil)
            }
        }
    }

    /// Where a moment of the recording is across a track `width` wide.
    private func x(_ moment: Int, _ width: CGFloat) -> CGFloat {
        let length = max(session.player.length, 1)
        return width * CGFloat(min(max(moment, 0), length)) / CGFloat(length)
    }

    /// The stretch across the track, never narrower than a mark.
    private func wide(_ stretch: Range<Int>, _ width: CGFloat) -> CGFloat {
        max(x(stretch.upperBound, width) - x(stretch.lowerBound, width), PolkaMeasure.stripPlaceLine)
    }

    private func track(_ heard: Int, open: Bool, size: CGSize) -> some View {
        let high = open ? PolkaMeasure.stripCell : PolkaRecordingRow.Look.strip.height
        let line = PolkaMeasure.soundLine
        return ZStack(alignment: .leading) {
            if let wave = session.wave {
                PolkaRecordingStripBars(wave: wave, columns: Int(size.width / PolkaRecordingRow.Look.strip.barStep)).equatable()
                    .frame(height: high)
            }
            if let view = session.stretchInView {
                RoundedRectangle(cornerRadius: PolkaRadius.xs).fill(PolkaColor.viewportFill)
                    .frame(width: wide(view, size.width), height: high + PolkaSpace.sm)
                    .offset(x: x(view.lowerBound, size.width))
            }
            if let segment = session.wholeSegment ?? session.grown(at: heard) {
                self.segment(open: open, high: high)
                    .frame(width: wide(segment, size.width))
                    .offset(x: x(segment.lowerBound, size.width))
            }
            // The cursor whole at the recording's ends too.
            Capsule().fill(PolkaColor.playhead)
                .frame(width: line, height: open ? size.height - PolkaSpace.xs : PolkaMeasure.stripMark + PolkaSpace.xs)
                .offset(x: min(max(x(heard, size.width) - line / 2, 0), max(size.width - line, 0)))
        }
        .frame(width: size.width, height: size.height, alignment: .leading)
    }

    /// The segment: thin, the kit's `edge` line; open, a place as in the notes' strip, `band` in an `edge` frame.
    @ViewBuilder
    private func segment(open: Bool, high: CGFloat) -> some View {
        if open {
            let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
            shape.fill(PolkaColor.band)
                .overlay { shape.strokeBorder(PolkaColor.edge, lineWidth: PolkaMeasure.stripCellChosen) }
                .frame(height: high)
        } else {
            Capsule().fill(PolkaColor.edge).frame(height: PolkaMeasure.stripPlaceLine)
        }
    }

    private func show(_ location: CGFloat, width: CGFloat) {
        guard width > 0 else { return }
        session.show(moment: Int(Double(min(max(location / width, 0), 1)) * Double(session.player.length)))
    }
}

/// The whole recording's wave as the strip's thin line of bars (canvas R-01: 1.4 wide, 3 apart), in `control-border`
/// as a row's bars not yet heard. Equal while the wave and the width are, so the sound moving makes none again.
struct PolkaRecordingStripBars: View, Equatable {
    let wave: RecordingWave
    let columns: Int

    var body: some View {
        PolkaRecordingBarsShape(heights: wave.columns(columns), look: .strip).fill(PolkaColor.controlBorder)
    }
}
