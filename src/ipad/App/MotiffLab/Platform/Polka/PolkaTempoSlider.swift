import SwiftUI

/// The tempo's slider (canvas IN-22): the track of every slider from the slowest share of the piece's tempo to the fastest, a
/// line in `edge` with its words over it where the piece's own tempo is, and what the two ends come to under them. The
/// thumb set within `tempo-snap` of the line stands on it. A tap or a drag anywhere along it sets the value; for VoiceOver it is
/// one adjustable element that says `spoken` and goes by `step`.
struct PolkaTempoSlider: View {
    let name: String
    let range: ClosedRange<Double>
    @Binding var value: Double
    /// The piece's own tempo.
    let whole: Double
    /// «темп пьесы 144».
    let wholeWords: String
    /// «14 (0.1×)» and «180 (1.25×)».
    let ends: (low: String, high: String)
    let spoken: String
    let step: (_ up: Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.xs) {
            PolkaAlong(part: Self.part(of: whole, in: range), inset: PolkaSize.sliderThumb / 2) {
                Text(wholeWords).polkaText(PolkaType.label).monospacedDigit().foregroundStyle(PolkaColor.edge)
                    .fixedSize()
            }
            GeometryReader { proxy in
                let run = max(proxy.size.width - PolkaSize.sliderThumb, 1)
                PolkaSliderTrack(at: run * Self.part(of: value, in: range), mark: run * Self.part(of: whole, in: range))
                    .frame(maxHeight: .infinity)
                    .polkaSlides { place in
                        let next = Self.value(at: place - PolkaSize.sliderThumb / 2, of: run, in: range, whole: whole)
                        if next != value { value = next }
                    }
            }
            .frame(height: PolkaSize.touchMin)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: PolkaSpace.sm) {
                    end(ends.low)
                    Spacer(minLength: PolkaSpace.sm)
                    end(ends.high)
                }
                VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                    end(ends.low)
                    end(ends.high).frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(name)
        .accessibilityValue(spoken)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(true)
            case .decrement: step(false)
            @unknown default: break
            }
        }
    }

    private func end(_ words: String) -> some View {
        Text(words).polkaText(PolkaType.pageNumber).monospacedDigit().foregroundStyle(PolkaColor.textMuted).fixedSize()
    }

    /// How far along the range `value` stands, 0 at its start and 1 at its end.
    static func part(of value: Double, in range: ClosedRange<Double>) -> CGFloat {
        let held = min(max(value, range.lowerBound), range.upperBound)
        return CGFloat((held - range.lowerBound) / (range.upperBound - range.lowerBound))
    }

    /// The value `x` points along a run of `run`; the piece's own tempo within `tempo-snap` of its line.
    static func value(at x: CGFloat, of run: CGFloat, in range: ClosedRange<Double>, whole: Double) -> Double {
        if abs(x - run * part(of: whole, in: range)) <= PolkaTempoMeasure.snap { return whole }
        let along = Double(min(max(x / run, 0), 1))
        return range.lowerBound + along * (range.upperBound - range.lowerBound)
    }
}

/// One view centred `part` of the way along the width it is given, between two insets, and never past its edges.
struct PolkaAlong: Layout {
    let part: CGFloat
    var inset: CGFloat = 0

    func sizeThatFits(_ proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let own = subviews.first?.sizeThatFits(.unspecified) ?? .zero
        return CGSize(width: max(proposal.width ?? own.width, own.width), height: own.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let view = subviews.first else { return }
        let width = view.sizeThatFits(.unspecified).width
        view.place(at: CGPoint(x: bounds.minX + Self.start(of: width, in: bounds.width, part: part, inset: inset), y: bounds.minY), proposal: .unspecified)
    }

    /// Where a view `width` wide starts in a room of `room`.
    static func start(of width: CGFloat, in room: CGFloat, part: CGFloat, inset: CGFloat) -> CGFloat {
        let middle = inset + part * (room - 2 * inset)
        return min(max(middle - width / 2, 0), max(room - width, 0))
    }
}
