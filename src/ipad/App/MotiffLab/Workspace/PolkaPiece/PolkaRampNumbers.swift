import SwiftUI

/// The four numbers of «Ускорять по кругу» in the speed's popover (canvas B-65), each a drop-down list of its own. None
/// is cut and they are of one height (E-ramp-10): in one row, each as wide as its words and an equal share of the rest,
/// where they fit; else two by two, what the pace goes from and to beside how it steps; at a large text one under
/// another.
struct PolkaRampNumbers: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            PolkaSegmentsRow(spacing: PolkaSpace.sm) {
                bounds
                pacing
            }
            PolkaSegmentsRow(spacing: PolkaSpace.sm) {
                VStack(spacing: PolkaSpace.sm) { bounds }.accessibilityElement(children: .contain)
                VStack(spacing: PolkaSpace.sm) { pacing }.accessibilityElement(children: .contain)
            }
            VStack(spacing: PolkaSpace.sm) {
                bounds
                pacing
            }
        }
    }

    @ViewBuilder private var bounds: some View {
        number("polkaPiece.ramp.from", TempoRamp.fromChoices, \.from) { $0.starting(at: $1) }
        number("polkaPiece.ramp.to", tempo.rampNumbers.toOffered, \.to) { numbers, to in
            var next = numbers
            next.to = to
            return next
        }
    }

    @ViewBuilder private var pacing: some View {
        number("polkaPiece.ramp.step", TempoRamp.stepChoices, \.step, words: { text.format("polkaPiece.ramp.stepValue", String($0)) }) { numbers, step in
            var next = numbers
            next.step = step
            return next
        }
        number("polkaPiece.ramp.every", TempoRamp.everyChoices, \.every, words: { text.count("polkaPiece.laps", $0) }) { numbers, every in
            var next = numbers
            next.every = every
            return next
        }
    }

    /// One of the ramp's numbers as a drop-down list; a choice changes the numbers kept on this iPad, at once while it runs.
    private func number(_ caption: String, _ choices: [Int], _ value: KeyPath<TempoRamp, Int>,
                        words: ((Int) -> String)? = nil, change: @escaping (TempoRamp, Int) -> TempoRamp) -> some View {
        let say = words ?? text.percent
        return PolkaDropdown(caption: text[caption], options: choices.map { PolkaOption(value: $0, title: say($0)) },
                             selection: Binding(get: { tempo.rampNumbers[keyPath: value] },
                                                set: { tempo.rampNumbers = change(tempo.rampNumbers, $0) }),
                             fitsAll: true, tight: true)
    }
}
