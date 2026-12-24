import SwiftUI

/// The speed on either piece screen's shelf, the notes' tempo and the recording's speed alike (kit rules, «Скорость (и
/// у нот, и у записи)»; brief 4.4.5, 4.13.10, 7.26; canvas R-05): «−, число, +» (PolkaTempo; the number alone
/// where the shelf has no room for − and +, a third of the screen: they stand in the popover then, Andrei, 23.12), under
/// the number the beat it is heard at («♪ = 101», PS-01), whose − and + go to the
/// next value of 5 % (`behavior.speed-step`, `ClosedRange.stepped`: no steps of 1 %; a value between stays until then),
/// faster the longer they are held (PolkaHold), and whose number opens the popover: the speed large with
/// the beat it is heard at («♪ = 108», while the piece's tempo is known) and «Ввести свой» beside it (`own`, the notes',
/// B-65), or the title «Скорость» before it and a hint under the slider (the recording's, R-05); the presets 50 … 110 %
/// (`TempoReading.steps`, none chosen at a speed between them), the slider 25–150 % in the same steps with its ticks, and
/// under them what the screen adds (`extra`: the notes' ramp and piece tempo). It owns nothing but whether the popover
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
    /// Where the ramp takes the speed while it has not come there: «до 100 %» under the number in the beat's place, «75 % →
    /// 100» for VoiceOver, and brass on the slider.
    var target: Int?
    /// What the recording's popover adds to the hint under the slider («Высота звука не меняется»); with it the popover
    /// has a title and a hint (R-05), without it neither (B-65).
    var hint: String?
    /// «Ввести свой» in the popover's header, which the popover closes for.
    var own: PolkaAction?
    /// Why the speed cannot change now (the sound not ready).
    var unavailable: String?
    /// Whether the popover is open, kept by a caller whose speed changes its place in the view as the iPad turns (the
    /// recording's, from the shelf's first row to its second), so the popover stays open (E-speed-4); else its own.
    var isOpen: Binding<Bool>?
    /// What the screen adds under the slider, given the way to close the popover.
    @ViewBuilder let extra: (_ close: @escaping () -> Void) -> Extra
    @State private var ownOpen = false
    /// The shelf shows the number alone, so − and + are the popover's.
    @State private var stepsInside = false

    private var open: Binding<Bool> {
        isOpen ?? $ownOpen
    }

    var body: some View {
        // «− N +» where the shelf gives it the room, else the number alone (PolkaShelfLayout decides the room).
        ViewThatFits(in: .horizontal) {
            tempo(compact: false).onAppear { stepsInside = false }
            tempo(compact: true).onAppear { stepsInside = true }
        }
        .polkaPopover(isPresented: open, arrowEdge: .bottom) {
            PolkaSpeedPopover(percent: percent, text: text, range: range, reading: reading, target: target, hint: hint, own: closing(own),
                              step: stepsInside ? { step(up: $0) } : nil) {
                extra { open.wrappedValue = false }
            }
        }
    }

    /// `action` with the popover closed first (E-speed-5: no popover under the dialog).
    private func closing(_ action: PolkaAction?) -> PolkaAction? {
        action.map { action in
            PolkaAction(title: action.title) {
                open.wrappedValue = false
                action.perform()
            }
        }
    }

    private func tempo(compact: Bool) -> some View {
        let now = percent.wrappedValue
        return PolkaTempo(value: text.percent(now), caption: target.map { text.format("polkaPiece.speed.upTo", text.percent($0)) },
                          mark: target == nil ? reading?.beat(at: now).map { PolkaTempoMark.line($0, PolkaType.small) } : nil,
                          name: text["polkaPiece.tempo.name"],
                          slower: PolkaAction(title: text["polkaPiece.slower"]) { step(up: false) },
                          faster: PolkaAction(title: text["polkaPiece.faster"]) { step(up: true) },
                          canSlow: now > range.lowerBound, canSpeed: now < range.upperBound,
                          open: PolkaAction(title: text["polkaPiece.speed.open"], perform: show), accelerates: true, shelf: true,
                          compact: compact,
                          spoken: target.map { text.format("polkaPiece.tempo.ramp", String(now), String($0)) })
            // The beat, which the number's caption shows, in words.
            .polkaUnavailable(unavailable, hint: target == nil ? reading?.beatSpoken(at: now, text) ?? "" : "")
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

/// What the speed's number opens (canvas B-65, R-05): the speed with its beat, and beside it «Ввести свой» or before it
/// the title; the presets, the slider, the recording's hint and the screen's own rows, `size.speed-popover` wide or as
/// wide as the screen leaves room for. The control shows it; a screen makes it ahead (PolkaPieceSpeedAhead).
struct PolkaSpeedPopover<Extra: View>: View {
    let percent: Binding<Int>
    let text: UIText
    let range: ClosedRange<Int>
    let reading: TempoReading?
    let target: Int?
    let hint: String?
    let own: PolkaAction?
    /// A step slower or faster, where the shelf shows the number alone; nil where it has − and + itself.
    let step: ((_ up: Bool) -> Void)?
    @ViewBuilder let extra: () -> Extra
    @Environment(\.polkaPopoverWidth) private var room

    var body: some View {
        let now = percent.wrappedValue
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            HStack(spacing: PolkaSpace.md) {
                if hint != nil {
                    Text(text["polkaPiece.speed"]).polkaText(PolkaType.overline).foregroundStyle(PolkaColor.textMuted)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                }
                if let step {
                    PolkaTempo(value: text.percent(now), caption: nil, mark: beat(at: now, PolkaType.small), name: text["polkaPiece.tempo.name"],
                               slower: PolkaAction(title: text["polkaPiece.slower"]) { step(false) },
                               faster: PolkaAction(title: text["polkaPiece.faster"]) { step(true) },
                               canSlow: now > range.lowerBound, canSpeed: now < range.upperBound, accelerates: true, spoken: spoken(now))
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                        Text(text.percent(now)).polkaText(PolkaType.speedValue).monospacedDigit()
                        if let mark = beat(at: now, PolkaType.body) {
                            Text(mark).polkaText(PolkaType.body).foregroundStyle(PolkaColor.textMuted)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(hint == nil ? "\(text["polkaPiece.speed"]): \(spoken(now))" : spoken(now))
                }
                if hint == nil { Spacer(minLength: 0) }
                if let own {
                    Button(own.title, action: own.perform).buttonStyle(.polka(.normal, place: .panel))
                        .fixedSize()
                        .accessibilityLabel(text["polkaPiece.speed.ownSpoken"])
                        .accessibilityInputLabels([own.title, text["polkaPiece.speed.ownSpoken"]])
                }
            }
            PolkaPresets(name: text["polkaPiece.speed.steps"], options: TempoReading.steps.filter(range.contains).map {
                PolkaOption(value: $0, title: String($0), spoken: text.percent($0))
            }, selection: percent)
            PolkaSlider(name: text["polkaPiece.speed"], range: range, value: percent, step: PolkaBehavior.speedStep,
                        marks: TempoReading.sliderMarks, target: target, spoken: spoken)
            if let hint {
                Text(text.speedHint(adding: hint)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            extra()
        }
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.xs)
        .frame(width: min(PolkaSize.speedPopover - 2 * PolkaSpace.sm, room ?? .infinity), alignment: .leading)
    }

    /// The beat the speed is heard at, «♪ = 101», set in `style`; nil while the piece's tempo is not known.
    private func beat(at value: Int, _ style: PolkaTextStyle) -> AttributedString? {
        reading?.beat(at: value).map { PolkaTempoMark.line($0, style) }
    }

    /// The speed as VoiceOver says it: «70 %, 101 восьмых в минуту» while the beat is known.
    private func spoken(_ value: Int) -> String {
        [text.percent(value), reading?.beatSpoken(at: value, text)].compactMap { $0 }.joined(separator: ", ")
    }
}

private extension TempoReading {
    /// The beat the speed is heard at as a metronome mark writes it, in the note the meter counts as «Темп пьесы» does
    /// («♪ = 108» in 3/8, «𝅗𝅥 = 18» in 2/2, «♩ ≈ 39» for notes whose tempo a recording gave); nil while the piece's tempo
    /// is not known (a recording has no reading: it knows no bars yet; Andrei's answer 6 of 18.12: the line comes when a
    /// recording's bars are known, no guess before).
    func beat(at percent: Int) -> String? {
        known ? heardText(at: percent) : nil
    }

    /// The same for VoiceOver, which reads no note signs: «101 восьмых в минуту».
    func beatSpoken(at percent: Int, _ text: UIText) -> String? {
        known ? text.perMinute(heard(at: percent), counted) : nil
    }
}

extension UIText {
    /// A speed or size in percent, «70 %»: the one format of the shelf, its popover, «Ещё» and the resumed notice.
    func percent(_ value: Int) -> String {
        format("polkaPiece.percent", String(value))
    }

    /// Beats a minute in words, for VoiceOver, which reads no note signs: «101 восьмых в минуту».
    func perMinute(_ beats: Int, _ note: CountedNote) -> String {
        format("polkaPiece.speed.heard", String(beats), self["polkaPiece.note.\(note.name)"])
    }

    /// The hint under the speed's slider (R-05): how the slider and the shelf's − and + step, by the kit's step, then what
    /// the screen adds (the recording's «Высота звука не меняется»).
    func speedHint(adding more: String) -> String {
        format("polkaPiece.speed.howSteps", percent(PolkaBehavior.speedStep)) + " " + more
    }
}
