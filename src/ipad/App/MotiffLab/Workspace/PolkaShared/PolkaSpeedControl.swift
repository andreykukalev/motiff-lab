import SwiftUI

/// The speed on either piece screen's shelf, the notes' tempo and the recording's speed alike (kit rules, «Скорость (и
/// у нот, и у записи)»; brief 4.4.5, 4.13.10, 7.26; canvas R-05): «−, число, +» (PolkaTempo; the number alone
/// where the shelf has no room for − and +, canvas R-07), whose − and + go to the
/// next value of 5 % (`behavior.speed-step`, `ClosedRange.stepped`: no steps of 1 %; a value between stays until then),
/// faster the longer they are held (PolkaHold), and whose number opens the popover: «Скорость», the speed large with
/// the beat it is heard at («♩ = 39», while the piece's tempo is known), the presets 50 … 110 % (`TempoReading.steps`,
/// none chosen at a speed between them), the slider 25–150 % in the same steps with its ticks, a hint, and under them
/// what the screen adds (`extra`: the notes' own tempo, ramp and piece tempo). It owns nothing but whether the popover
/// is open, unless the caller keeps that (`isOpen`): the speed is the caller's, read and written through `percent` (the notes' `TempoSetting`, the recording's
/// `RecordingWorkKeeper`). Lives beside the piece screens, not in the kit, because it reads the tempo's rules
/// (Playback), which the kit may not.
struct PolkaSpeedControl<Extra: View>: View {
    /// The speed in percent; its `get` is read at each step, so a held − or + steps on from the speed as it now is.
    let percent: Binding<Int>
    let text: UIText
    var range = TempoReading.percentRange
    /// The piece's tempo as read, for the beat the speed is heard at; nil where there is none (a recording).
    var reading: TempoReading?
    /// What VoiceOver reads in place of the percent (the ramp's «75 % → 100»): the shelf shows the percent alone, in
    /// one width, so its centre never moves (brief 6.8.4 item 13).
    var spoken: String?
    /// What the screen adds to the hint under the slider (the recording's «Высота звука не меняется»).
    var hint: String?
    /// Why the speed cannot change now (the sound not ready).
    var unavailable: String?
    /// Whether the popover is open, kept by a caller whose speed changes its place in the view as the iPad turns (the
    /// recording's, from the shelf's first row to its second), so the popover stays open (E-speed-4); else its own.
    var isOpen: Binding<Bool>?
    /// What the screen adds under the slider, given the way to close the popover.
    @ViewBuilder let extra: (_ close: @escaping () -> Void) -> Extra
    @State private var ownOpen = false

    private var open: Binding<Bool> {
        isOpen ?? $ownOpen
    }

    var body: some View {
        // R-07: «− N +» where the shelf gives it the room, else the number alone (PolkaShelfLayout decides the room).
        ViewThatFits(in: .horizontal) {
            tempo(compact: false)
            tempo(compact: true)
        }
        .polkaPopover(isPresented: open, arrowEdge: .bottom) {
            PolkaSpeedPopover(percent: percent, text: text, range: range, reading: reading, hint: hint) {
                extra { open.wrappedValue = false }
            }
        }
    }

    private func tempo(compact: Bool) -> some View {
        let now = percent.wrappedValue
        return PolkaTempo(value: text.percent(now), caption: nil, name: text["polkaPiece.tempo.name"],
                          slower: PolkaAction(title: text["polkaPiece.slower"]) { step(up: false) },
                          faster: PolkaAction(title: text["polkaPiece.faster"]) { step(up: true) },
                          canSlow: now > range.lowerBound, canSpeed: now < range.upperBound,
                          open: PolkaAction(title: text["polkaPiece.speed.open"], perform: show), accelerates: true, shelf: true,
                          compact: compact, spoken: spoken)
            .polkaUnavailable(unavailable)
    }

    /// A step of − or + to the next value of the grid; none past the range's end.
    private func step(up: Bool) {
        let next = range.stepped(from: percent.wrappedValue, by: PolkaBehavior.speedStep, up: up)
        if next != percent.wrappedValue { percent.wrappedValue = next }
    }

    private func show() {
        PolkaSpeed.untilDrawn(PolkaSpeed.speedPopoverFirstFrame)
        open.wrappedValue = true
    }
}

extension PolkaSpeedControl where Extra == EmptyView {
    /// The speed with nothing of the screen's own under the slider (the recording's).
    init(percent: Binding<Int>, text: UIText, range: ClosedRange<Int> = TempoReading.percentRange,
         hint: String? = nil, unavailable: String? = nil, isOpen: Binding<Bool>? = nil) {
        self.init(percent: percent, text: text, range: range, hint: hint, unavailable: unavailable,
                  isOpen: isOpen) { _ in EmptyView() }
    }
}

/// What the speed's number opens (canvas R-05): the title and the speed with its beat in one row, the presets, the
/// slider, the hint (R-05's, `hint`) and the screen's own rows, `size.speed-popover` wide or as wide as the screen leaves
/// room for.
private struct PolkaSpeedPopover<Extra: View>: View {
    let percent: Binding<Int>
    let text: UIText
    let range: ClosedRange<Int>
    let reading: TempoReading?
    let hint: String?
    @ViewBuilder let extra: () -> Extra
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let now = percent.wrappedValue
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                Text(text["polkaPiece.speed"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                    Text(text.percent(now)).polkaText(PolkaType.speedValue).monospacedDigit()
                    if let mark = beat(at: now) {
                        Text(mark).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken(now))
            }
            PolkaPresets(name: text["polkaPiece.speed.steps"], options: TempoReading.steps.filter(range.contains).map {
                PolkaOption(value: $0, title: String($0), spoken: text.percent($0))
            }, selection: percent)
            PolkaSlider(name: text["polkaPiece.speed"], range: range, value: percent, step: PolkaBehavior.speedStep,
                        marks: TempoReading.sliderMarks, spoken: spoken)
            Text(text.speedHint(adding: hint)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            extra()
        }
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(width: min(PolkaSize.speedPopover - 2 * PolkaSpace.sm, room ?? .infinity), alignment: .leading)
    }

    /// The beat the speed is heard at as a metronome mark writes it, in the note the meter counts as «Темп пьесы» does
    /// («♩ = 39», «𝅗𝅥 = 18» in 2/2, «♩. = 40» in 6/8; «♩ ≈ 39» for notes whose tempo a
    /// recording gave); nil while the piece's tempo is not known, and on a recording, which knows no bars yet (Andrei's
    /// answer 6 of 18.12: the line comes when a recording's bars are known, no guess before).
    private func beat(at percent: Int) -> String? {
        guard let reading, reading.known else { return nil }
        return reading.countedHeardText(at: percent)
    }

    /// The speed as VoiceOver says it: «70 %, = 39 четвертей в минуту» while the beat is known.
    private func spoken(_ value: Int) -> String {
        guard let reading, reading.known else { return text.percent(value) }
        let key = reading.halfBeat ? "polkaPiece.speed.halfHeard"
            : reading.dotted ? "polkaPiece.speed.dottedHeard" : "polkaPiece.speed.heard"
        return [text.percent(value), text.format(key, String(reading.countedHeard(at: value)))].joined(separator: ", ")
    }

}

extension UIText {
    /// A speed or size in percent, «70 %»: the one format of the shelf, its popover, «Ещё» and the resumed notice.
    func percent(_ value: Int) -> String {
        format("polkaPiece.percent", String(value))
    }

    /// The hint under the speed's slider (R-05): how the slider and the shelf's − and + step, by the kit's step, then what
    /// the screen adds (the recording's «Высота звука не меняется»).
    func speedHint(adding more: String?) -> String {
        [format("polkaPiece.speed.howSteps", percent(PolkaBehavior.speedStep)), more].compactMap { $0 }.joined(separator: " ")
    }
}
