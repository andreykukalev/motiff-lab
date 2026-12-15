import SwiftUI

/// The waveform across the screen with the play cursor where the sound is (`RecordingListening.shared`, the player under
/// it): a tap puts the sound there. For VoiceOver it is one adjustable element, which moves the sound by
/// `RecordingWave.step`, so no gesture is the only way.
struct RecordingWaveView: View {
    let wave: RecordingWave
    /// The recording's sound kept on this iPad.
    let url: URL
    let text: UIText
    @ObservedObject private var listening = RecordingListening.shared

    /// One column every this many points, drawn half as wide.
    private var pitch: CGFloat { CGFloat.ds("s-1") }

    var body: some View {
        GeometryReader { area in
            let at = RecordingWave.share(of: listening.elapsed, length: listening.length) * area.size.width
            ZStack(alignment: .topLeading) {
                Canvas { context, size in draw(in: &context, size: size, cursor: at) }
                Rectangle()
                    .fill(Color.ds("accent"))
                    .frame(width: pitch / 2, height: area.size.height)
                    .offset(x: at - pitch / 4)
            }
            .contentShape(Rectangle())
            .onTapGesture { point in
                move(to: RecordingWave.moment(at: point.x / max(1, area.size.width), length: listening.length))
            }
        }
        .accessibilityElement()
        .accessibilityLabel(text["recording.wave"])
        .accessibilityValue(text.format("sources.sheet.seekValue", SourceLayers.duration(listening.elapsed), SourceLayers.duration(listening.length)))
        .accessibilityHint(text["recording.waveHint"])
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: move(to: listening.elapsed + RecordingWave.step)
            case .decrement: move(to: listening.elapsed - RecordingWave.step)
            @unknown default: break
            }
        }
    }

    /// The columns, each as loud as its stretch, centred on the middle line: the part heard in the ink, the rest fainter.
    private func draw(in context: inout GraphicsContext, size: CGSize, cursor: CGFloat) {
        let columns = wave.columns(Int(size.width / pitch))
        for (index, share) in columns.enumerated() {
            let x = CGFloat(index) * pitch
            let height = max(pitch / 2, CGFloat(share) * size.height)
            let column = CGRect(x: x, y: (size.height - height) / 2, width: pitch / 2, height: height)
            context.fill(Path(roundedRect: column, cornerRadius: pitch / 4), with: .color(Color.ds(x < cursor ? "ink-2" : "ink-3")))
        }
    }

    /// The sound moved to a moment, kept within the recording; playing, it goes on from there.
    private func move(to moment: Int) {
        listening.load(url)
        listening.seek(to: moment)
    }
}
