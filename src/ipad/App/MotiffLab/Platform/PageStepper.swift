import SwiftUI

/// A number with − and + at the size of a fingertip, adjustable as one element by VoiceOver: a page of a PDF's parts
/// (`Pdf/PiecePartsSheet`), since v1.4 a draft's place's first and last bar (`DraftLengthRow`), since v1.7 the step of
/// «Ноты крупнее», shown as its percent (`shown`, `PageViewMenu`). A − or + held steps on and on, faster the longer it is
/// held, as the platform's steppers do (v1.5, answer 15: a place of a 300-bar piece is not 300 taps); within `range` (the
/// file's pages, a place's bars, the steps), where given, the − at its lower end and the + at its upper end are off,
/// which also ends a hold there.
struct PageStepper: View {
    let label: String
    let spoken: String
    let value: Int
    var range: ClosedRange<Int>?
    /// The value as shown and spoken («170 %»), else the number itself.
    var shown: String?
    let step: (Int) -> Void

    private var valueText: String { shown ?? String(value) }

    var body: some View {
        HStack(spacing: CGFloat.ds("s-2")) {
            Text(label).dsType(.label).foregroundStyle(Color.ds("ink-2"))
            stepButton("−", by: -1, off: range.map { value <= $0.lowerBound } ?? false)
            Text(valueText)
                .dsType(.bodyStrong)
                .monospacedDigit()
                .foregroundStyle(Color.ds("ink"))
                .frame(minWidth: CGFloat.ds("s-8"))
            stepButton("+", by: 1, off: range.map { value >= $0.upperBound } ?? false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
        .accessibilityValue(valueText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: step(1)
            case .decrement: step(-1)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ sign: String, by amount: Int, off: Bool) -> some View {
        Button {
            step(amount)
        } label: {
            Text(sign)
                .dsType(.heading)
                .frame(width: CGFloat.ds("h-touch"), height: CGFloat.ds("h-touch"))
        }
        .buttonStyle(DSButtonStyle(kind: .secondary, compact: true))
        .buttonRepeatBehavior(.enabled)
        .disabled(off)
    }
}
