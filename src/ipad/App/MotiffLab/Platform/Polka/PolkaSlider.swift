import SwiftUI

/// A slider on paper (canvas B-65; the kit's rules name none yet, so its track, thumb and the thumb's frame are the
/// canvas's, PolkaMeasure): a `line` track with its part up to the value in `ink`, and a `paper` thumb in an `ink`
/// frame, in a row 44 high that takes the touch anywhere along it. A tap or a drag along the row sets the whole value
/// under the finger; a drag across it is the panel's scrolling, which goes on beside the slider's own gesture. For
/// VoiceOver one adjustable element named by `name`, its value said by `spoken`, a swipe one step.
struct PolkaSlider: View {
    let name: String
    let range: ClosedRange<Int>
    @Binding var value: Int
    let spoken: (Int) -> String

    var body: some View {
        GeometryReader { proxy in
            let thumb = PolkaMeasure.sliderThumb
            let run = max(proxy.size.width - thumb, 1)
            let at = run * Self.part(of: value, in: range)
            ZStack(alignment: .leading) {
                Capsule().fill(PolkaColor.line).frame(height: PolkaMeasure.sliderTrack)
                Capsule().fill(PolkaColor.ink).frame(width: at + thumb / 2, height: PolkaMeasure.sliderTrack)
                Circle().fill(PolkaColor.paper)
                    .overlay { Circle().strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.sliderThumbBorder) }
                    .frame(width: thumb, height: thumb)
                    .offset(x: at)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { place in slide(to: place.x, of: run) }
            .simultaneousGesture(DragGesture().onChanged { touch in
                if abs(touch.translation.width) > abs(touch.translation.height) { slide(to: touch.location.x, of: run) }
            })
        }
        .frame(height: PolkaSize.touchMin)
        .accessibilityElement()
        .accessibilityLabel(name)
        .accessibilityValue(spoken(value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(value + 1, range.upperBound)
            case .decrement: value = max(value - 1, range.lowerBound)
            @unknown default: break
            }
        }
    }

    /// Sets the value under a touch at `x` of the row, the thumb's middle `run` long.
    private func slide(to x: CGFloat, of run: CGFloat) {
        let now = Self.value(at: (x - PolkaMeasure.sliderThumb / 2) / run, in: range)
        if now != value { value = now }
    }

    /// How far along its range `value` stands, 0 at the start and 1 at the end.
    static func part(of value: Int, in range: ClosedRange<Int>) -> CGFloat {
        guard range.upperBound > range.lowerBound else { return 0 }
        let held = min(max(value, range.lowerBound), range.upperBound)
        return CGFloat(held - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
    }

    /// The whole value nearest to `part` of the way along the range, held within it.
    static func value(at part: CGFloat, in range: ClosedRange<Int>) -> Int {
        let held = min(max(part, 0), 1)
        return range.lowerBound + Int((held * CGFloat(range.upperBound - range.lowerBound)).rounded())
    }
}
