import SwiftUI

/// The speed on the recording's shelf (canvas R-05; brief 4.13.10, 7.26), until build 1.34 gives it five values of its own
/// (ZV-37); the notes' tempo is PolkaPieceTempo. «−, число, +» (PolkaTempo; the number alone where the shelf has no room for − and
/// +, a third of the screen: they stand in the popover then, Andrei, 23.12), whose − and + go to the next value of 5 %
/// (`ClosedRange.stepped`: no steps of 1 %; a value between stays until then), faster the longer they are held (PolkaHold), and
/// whose number opens the popover: the title with the speed large, the presets 50 … 110 % (none chosen at a speed between them),
/// the slider 25–150 % in the same steps with its ticks, and a hint. The speed is the caller's, read and written through
/// `percent` (`RecordingWorkKeeper`).
struct PolkaSpeedControl: View {
    /// The speed in percent; its `get` is read at each step, so a held − or + steps on from the speed as it now is.
    let percent: Binding<Int>
    let text: UIText
    var range = RecordingSpeed.range
    /// What the hint under the slider adds («Высота звука не меняется»).
    let hint: String
    /// Why the speed cannot change now (the sound not ready).
    var unavailable: String?
    /// Whether the popover is open, kept by the caller, where the speed changes its place in the view as the iPad turns (from
    /// the shelf's first row to its second), so the popover stays open (E-speed-4).
    @Binding var isOpen: Bool
    /// The shelf shows the number alone, so − and + are the popover's.
    @State private var stepsInside = false

    var body: some View {
        // «− N +» where the shelf gives it the room, else the number alone (PolkaShelfLayout decides the room).
        ViewThatFits(in: .horizontal) {
            tempo(compact: false).onAppear { stepsInside = false }
            tempo(compact: true).onAppear { stepsInside = true }
        }
        .polkaPopover(isPresented: $isOpen, arrowEdge: .bottom) {
            PolkaSpeedPopover(percent: percent, text: text, range: range, hint: hint, step: stepsInside ? { step(up: $0) } : nil)
        }
    }

    private func tempo(compact: Bool) -> some View {
        let now = percent.wrappedValue
        return PolkaTempo(value: text.percent(now), caption: nil, name: text["polkaPiece.tempo.name"],
                          slower: PolkaAction(title: text["polkaPiece.slower"]) { step(up: false) },
                          faster: PolkaAction(title: text["polkaPiece.faster"]) { step(up: true) },
                          canSlow: now > range.lowerBound, canSpeed: now < range.upperBound,
                          open: PolkaAction(title: text["polkaPiece.speed.open"], perform: show), accelerates: true,
                          look: .shelfCount, compact: compact)
            .polkaUnavailable(unavailable)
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
    /// A step slower or faster, where the shelf shows the number alone; nil where it has − and + itself.
    let step: ((_ up: Bool) -> Void)?
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let now = percent.wrappedValue
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            HStack(spacing: PolkaSpace.md) {
                Text(text["polkaPiece.speed"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if let step {
                    PolkaTempo(value: text.percent(now), caption: nil, name: text["polkaPiece.tempo.name"],
                               slower: PolkaAction(title: text["polkaPiece.slower"]) { step(false) },
                               faster: PolkaAction(title: text["polkaPiece.faster"]) { step(true) },
                               canSlow: now > range.lowerBound, canSpeed: now < range.upperBound, accelerates: true)
                } else {
                    Text(text.percent(now)).polkaText(PolkaType.speedValue).monospacedDigit()
                }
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
