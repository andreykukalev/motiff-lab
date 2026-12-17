import SwiftUI

/// A slider on paper (canvas B-65; the kit's rules name none yet, so its track, thumb and the thumb's frame are the
/// canvas's, PolkaMeasure): a `line` track with its part up to the value in `ink`, and a `paper` thumb in an `ink`
/// frame, in a row 44 high that takes the touch anywhere along it. A tap or a drag along the row sets the value on the
/// slider's grid (every `step` from the range's start) nearest the finger; a drag across it is the panel's scrolling,
/// which goes on beside the slider's own gesture. For VoiceOver one adjustable element named by `name`, its value said
/// by `spoken`, a swipe one step to the grid's next value (`ClosedRange.stepped`).
struct PolkaSlider: View {
    let name: String
    let range: ClosedRange<Int>
    @Binding var value: Int
    var step = 1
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
            case .increment: value = range.stepped(from: value, by: step, up: true)
            case .decrement: value = range.stepped(from: value, by: step, up: false)
            @unknown default: break
            }
        }
    }

    /// Sets the value under a touch at `x` of the row, the thumb's middle `run` long.
    private func slide(to x: CGFloat, of run: CGFloat) {
        let now = Self.value(at: (x - PolkaMeasure.sliderThumb / 2) / run, in: range, step: step)
        if now != value { value = now }
    }

    /// How far along its range `value` stands, 0 at the start and 1 at the end.
    static func part(of value: Int, in range: ClosedRange<Int>) -> CGFloat {
        guard range.upperBound > range.lowerBound else { return 0 }
        let held = min(max(value, range.lowerBound), range.upperBound)
        return CGFloat(held - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
    }

    /// The value of the grid (every `step` from the range's start) nearest to `part` of the way along the range, held
    /// within it.
    static func value(at part: CGFloat, in range: ClosedRange<Int>, step: Int = 1) -> Int {
        let held = min(max(part, 0), 1)
        let steps = (held * CGFloat(range.upperBound - range.lowerBound) / CGFloat(max(step, 1))).rounded()
        return min(range.lowerBound + Int(steps) * max(step, 1), range.upperBound)
    }
}

extension ClosedRange where Bound == Int {
    /// One step of `step` from `value` up or down to the next value of the grid that starts at the range's start, held
    /// within the range: by 5 from 25, 69 goes to 65 or 70, and 70 to 65 or 75. A value off the grid (a tempo typed, the
    /// ramp's step, an older file) stays as it is until a step moves it (kit rules, «Скорость»: «Шагов по 1 % нет»).
    /// The one rule of the speed's − and +, its VoiceOver step and its slider's (E-speed-1).
    func stepped(from value: Int, by step: Int, up: Bool) -> Int {
        let step = Swift.max(step, 1)
        let from = Swift.min(Swift.max(value, lowerBound), upperBound) - lowerBound
        let next = up ? (from / step + 1) * step : Swift.max(from - 1, 0) / step * step
        return Swift.min(Swift.max(lowerBound + next, lowerBound), upperBound)
    }
}
