import SwiftUI

/// The speed in the recording's bar (kit rules, «Запись: подбор на слух»; canvas ZV-01, ZV-05): «0.7×», lit while it is not the recording's
/// own, with its sign where it is `record-speed` wide. It opens the popover: the title with the speed between − and + (`ClosedRange.stepped`:
/// 5 % a step, faster the longer they are held, PolkaHold), the presets 50 … 110 % (none chosen at a speed between them), the slider 25–150 %
/// in the same steps with its ticks, and a hint; five values of its own come with ZV-37 (build 1.34, part 2). The speed is the caller's,
/// read and written through `percent` (`RecordingWorkKeeper`).
struct PolkaSpeedControl: View {
    /// The speed in percent; its `get` is read at each step, so a held − or + steps on from the speed as it now is.
    let percent: Binding<Int>
    let text: UIText
    var range = RecordingSpeed.range
    /// What the hint under the slider adds («Высота звука не меняется»).
    let hint: String
    var width = PolkaRecordMeasure.speed
    /// Why the speed cannot change now (the sound not ready).
    var unavailable: String?
    /// Whether the popover is open, kept by the caller, where the button changes its place in the view as the iPad turns, so the popover
    /// stays open (E-speed-4).
    @Binding var isOpen: Bool

    var body: some View {
        let now = percent.wrappedValue
        PolkaRecordingButton(title: text["polkaPiece.speed"], width: width, lit: now != RecordingSpeed.own, saysLit: false,
                             unavailable: unavailable, action: show) {
            if width >= PolkaRecordMeasure.speed { PolkaIcon(.speed, size: PolkaRecordMeasure.iconLoop) }
            Text(TempoShare.text(TempoShare.share(now)) + "×")
        }
        .accessibilityValue(text.percent(now))
        .accessibilityAdjustableAction { step(up: $0 == .increment) }
        .accessibilityIdentifier("ml-recording-speed")
        .polkaPopover(isPresented: $isOpen, arrowEdge: .bottom) {
            PolkaSpeedPopover(percent: percent, text: text, range: range, hint: hint, step: { step(up: $0) })
        }
    }

    /// A step of − or + to the next value of the grid; none past the range's end.
    private func step(up: Bool) {
        let next = range.stepped(from: percent.wrappedValue, by: PolkaTempoMeasure.recordingStep, up: up)
        if next != percent.wrappedValue { percent.wrappedValue = next }
    }

    private func show() {
        PolkaSpeed.untilDrawn(PolkaSpeed.speedPopoverFirstFrame)
        isOpen = true
    }
}

/// What the speed's number opens (canvas R-05): the title before the speed, the presets, the slider and the hint,
/// `size.speed-popover` wide or as wide as the screen leaves room for.
struct PolkaSpeedPopover: View {
    let percent: Binding<Int>
    let text: UIText
    let range: ClosedRange<Int>
    let hint: String
    /// A step slower or faster.
    let step: (_ up: Bool) -> Void
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let now = percent.wrappedValue
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            HStack(spacing: PolkaSpace.md) {
                Text(text["polkaPiece.speed"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                PolkaTempo(value: text.percent(now), caption: nil, name: text["polkaPiece.tempo.name"],
                           slower: PolkaAction(title: text["polkaPiece.slower"]) { step(false) },
                           faster: PolkaAction(title: text["polkaPiece.faster"]) { step(true) },
                           canSlow: now > range.lowerBound, canSpeed: now < range.upperBound, accelerates: true)
            }
            PolkaPresets(name: text["polkaPiece.speed.steps"], options: RecordingSpeed.presets.filter(range.contains).map {
                PolkaOption(value: $0, title: String($0), spoken: text.percent($0))
            }, selection: percent)
            PolkaSlider(name: text["polkaPiece.speed"], range: range, value: percent, step: PolkaTempoMeasure.recordingStep,
                        marks: RecordingSpeed.sliderMarks, spoken: text.percent)
            Text(text.speedHint(adding: hint)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(width: min(PolkaSize.speedPopover - 2 * PolkaSpace.sm, room ?? .infinity), alignment: .leading)
    }
}

extension UIText {
    /// A recording's speed or a PDF page's size in percent, «70 %».
    func percent(_ value: Int) -> String {
        format("polkaPiece.percent", String(value))
    }

    /// Beats a minute in words, for VoiceOver, which reads no note signs: «101 восьмых в минуту».
    func perMinute(_ beats: Int, _ note: CountedNote) -> String {
        format("polkaPiece.speed.heard", String(beats), self["polkaPiece.note.\(note.name)"])
    }

    /// The hint under the speed's slider (R-05): how the slider and the shelf's − and + step, then what the screen adds
    /// («Высота звука не меняется»).
    func speedHint(adding more: String) -> String {
        format("polkaPiece.speed.howSteps", percent(PolkaTempoMeasure.recordingStep)) + " " + more
    }
}
