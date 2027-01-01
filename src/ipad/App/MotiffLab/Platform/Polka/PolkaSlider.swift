import SwiftUI

/// A slider on paper (canvas R-05; `size.slider`): a `line` track with its part up to the value in `ink`, a `paper`
/// thumb in an `ink` frame, and the ticks under the track, one every `step` and a long one with its number at every
/// multiple of `marks` (25, 50, … 150), all in a row `size.slider.height` high that takes the touch anywhere
/// along it, so the thumb's touch is wider than the 44 the kit asks. A tap or a drag along the row sets the value on the
/// slider's grid (the multiples of `step`, and the range's two ends) nearest the finger; a drag across it scrolls what holds it,
/// which goes on beside the slider's own gesture. For VoiceOver one adjustable element named by `name`, its value said
/// by `spoken`, a swipe one step to the grid's next value (`ClosedRange.stepped`); the ticks and numbers are not read.
struct PolkaSlider: View {
    let name: String
    let range: ClosedRange<Int>
    @Binding var value: Int
    var step = 1
    /// Every how many the long ticks and their numbers stand.
    let marks: Int
    let spoken: (Int) -> String

    var body: some View {
        GeometryReader { proxy in
            let thumb = PolkaSize.sliderThumb
            let run = max(proxy.size.width - thumb, 1)
            let at = run * Self.part(of: value, in: range)
            VStack(alignment: .leading, spacing: PolkaSpace.xxs) {
                PolkaSliderTrack(at: at)
                ticks(along: run)
                numbers(along: run)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .polkaSlides { place in slide(to: place, of: run) }
        }
        .frame(height: PolkaSize.sliderHeight)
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

    /// A tick at every value of the grid, the long ones at every multiple of `marks`, in `control-border`.
    private func ticks(along run: CGFloat) -> some View {
        Canvas { context, _ in
            for tick in Self.ticks(in: range, step: step, marks: marks) {
                let x = PolkaSize.sliderThumb / 2 + run * Self.part(of: tick.value, in: range)
                let width = PolkaSize.sliderTickWidth
                let length = tick.long ? PolkaSize.sliderTickMajor : PolkaSize.sliderTick
                let shape = Path(CGRect(x: x - width / 2, y: 0, width: width, height: length))
                context.fill(shape, with: .color(PolkaColor.controlBorder))
            }
        }
        .frame(height: PolkaSize.sliderTickMajor)
    }

    /// The numbers under the long ticks, each centred on its tick (a frame of no width at the tick's place).
    private func numbers(along run: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            ForEach(Self.ticks(in: range, step: step, marks: marks).filter(\.long), id: \.value) { tick in
                Text(String(tick.value)).polkaText(PolkaType.small).monospacedDigit().foregroundStyle(PolkaColor.textMuted)
                    .fixedSize()
                    .frame(width: 0)
                    .offset(x: PolkaSize.sliderThumb / 2 + run * Self.part(of: tick.value, in: range))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Sets the value under a touch at `x` of the row, the thumb's middle `run` long.
    private func slide(to x: CGFloat, of run: CGFloat) {
        let now = Self.value(at: (x - PolkaSize.sliderThumb / 2) / run, in: range, step: step)
        if now != value { value = now }
    }

    /// The ticks under the track: one at every multiple of `step` in the range, long at every multiple of `marks`; at
    /// 25–150 by 5 with marks of 25, 26 ticks, the long ones at 25, 50, … 150; from a recording's lower limit of 63, the
    /// first at 65.
    static func ticks(in range: ClosedRange<Int>, step: Int, marks: Int) -> [Tick] {
        let step = max(step, 1)
        let first = (range.lowerBound - 1).floored(to: step) + step
        return stride(from: first, through: range.upperBound, by: step).map {
            Tick(value: $0, long: $0 % max(marks, 1) == 0)
        }
    }

    /// A tick under the track: the value it stands at, and whether it is a long one with its number.
    struct Tick: Hashable {
        let value: Int
        let long: Bool
    }

    /// How far along its range `value` stands, 0 at the start and 1 at the end.
    static func part(of value: Int, in range: ClosedRange<Int>) -> CGFloat {
        guard range.upperBound > range.lowerBound else { return 0 }
        let held = min(max(value, range.lowerBound), range.upperBound)
        return CGFloat(held - range.lowerBound) / CGFloat(range.upperBound - range.lowerBound)
    }

    /// The value of the grid (the multiples of `step`, and the range's two ends) nearest to `part` of the way along the
    /// range, held within it.
    static func value(at part: CGFloat, in range: ClosedRange<Int>, step: Int = 1) -> Int {
        let step = max(step, 1)
        let held = min(max(part, 0), 1)
        let raw = CGFloat(range.lowerBound) + held * CGFloat(range.upperBound - range.lowerBound)
        let down = Int(raw.rounded(.down)).floored(to: step)
        let below = max(down, range.lowerBound)
        let above = min(down + step, range.upperBound)
        return raw - CGFloat(below) < CGFloat(above) - raw ? below : above
    }
}

/// A slider's track, `ink` from `from`, its start, to its thumb `at` points along it, in `paper` framed in `ink`; with `mark`, a line in `edge` across it
/// that far along, under the thumb.
struct PolkaSliderTrack: View {
    let at: CGFloat
    var from: CGFloat = 0
    var mark: CGFloat?

    var body: some View {
        let thumb = PolkaSize.sliderThumb
        ZStack(alignment: .leading) {
            Capsule().fill(PolkaColor.line).frame(height: PolkaSize.sliderTrack).padding(.horizontal, thumb / 2)
            Capsule().fill(PolkaColor.ink).frame(width: abs(at - from), height: PolkaSize.sliderTrack).offset(x: thumb / 2 + min(at, from))
            if let mark {
                Capsule().fill(PolkaColor.edge).frame(width: PolkaTempoMeasure.mark, height: PolkaTempoMeasure.markHeight)
                    .offset(x: (thumb - PolkaTempoMeasure.mark) / 2 + mark)
            }
            Circle().fill(PolkaColor.raised)
                .overlay { Circle().strokeBorder(PolkaColor.ink, lineWidth: PolkaMeasure.sliderThumbBorder) }
                .frame(width: thumb, height: thumb)
                .offset(x: at)
        }
    }
}

extension View {
    /// A tap or a drag along the view hands over how far along it the finger is; a drag across it stays the scroll's of what
    /// holds it, and a finger that slipped as a list was led is a tap still.
    func polkaSlides(to place: @escaping (CGFloat) -> Void) -> some View {
        contentShape(Rectangle())
            .onTapGesture(coordinateSpace: .local) { place($0.x) }
            .polkaListTouch { place($0.x) }
            .simultaneousGesture(DragGesture().onChanged { touch in
                if abs(touch.translation.width) > abs(touch.translation.height) { place(touch.location.x) }
            })
    }
}

extension ClosedRange where Bound == Int {
    /// One step of `step` from `value` up or down to the next multiple of `step`, held within the range: by 5, 69 goes
    /// to 65 or 70, and 70 to 65 or 75. The grid is anchored at 0, not at the range's start, so a recording's lower limit
    /// from music-core that is no multiple of 5 (63) leaves no value off the grid but itself: 63 goes up to 65. A value
    /// off the grid (a tempo typed, the ramp's step, an older file) stays as it is until a step moves it (kit rules,
    /// «Скорость»: «Шагов по 1 % нет»). The one rule of the speed's − and +, its VoiceOver step and its slider's (E-speed-1).
    func stepped(from value: Int, by step: Int, up: Bool) -> Int {
        let step = Swift.max(step, 1)
        let from = Swift.min(Swift.max(value, lowerBound), upperBound)
        let next = up ? from.floored(to: step) + step : (from - 1).floored(to: step)
        return Swift.min(Swift.max(next, lowerBound), upperBound)
    }
}

private extension Int {
    /// The multiple of `step` (above 0) at or below this number, below 0 too.
    func floored(to step: Int) -> Int {
        (self >= 0 ? self / step : (self - step + 1) / step) * step
    }
}
