import SwiftUI

/// What the notes add under the slider of the speed's popover (PolkaSpeedControl; brief 4.4.4–4.4.6; canvas B-65's
/// rows under R-05's popover): «Ввести свой», which asks for the tempo to play at (`enterOwn`, PolkaOwnTempo), while
/// the piece's tempo is known; the repeat that speeds up with each lap (TempoRamp: its switch, its four numbers, the
/// lap it is on); and the piece's tempo with where it comes from, on one line in the note the meter counts
/// (`pieceLine`). Only the player's tempo (TempoSetting) changes here; the piece's stays. The popover took the place of the side panel «Скорость» (lead's proposal of 17.12,
/// question 2 to Andrei).
struct PolkaPieceSpeed: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var tempo: TempoSetting
    @ObservedObject var selection: SelectionModel
    let enterOwn: () -> Void

    init(session: PolkaPieceSession, enterOwn: @escaping () -> Void) {
        self.session = session
        self.enterOwn = enterOwn
        tempo = session.player.tempo
        selection = session.score.selectionModel
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if tempo.reading?.known == true {
                Button(text["polkaPiece.speed.own"], action: enterOwn).buttonStyle(.polka(.normal, place: .panel))
                    .accessibilityLabel(text["polkaPiece.speed.ownSpoken"])
                // The rule parts «Ввести свой» from the ramp; without it the ramp follows the slider, no rule between.
                PolkaRule()
            }
            ramp
            if let reading = tempo.reading, let line = Self.pieceLine(reading, text: text) {
                PolkaRule()
                pieceTempo(line, note: reading.countedNote)
            }
        }
    }

    /// «Ускорять по кругу»: on over the place, its numbers, and while it runs the lap and the tempo it is at.
    @ViewBuilder private var ramp: some View {
        PolkaToggle(title: text["polkaPiece.ramp"], detail: text["polkaPiece.ramp.detail"],
                    isOn: Binding(get: { tempo.ramp != nil }, set: { session.setRamp($0) }),
                    unavailable: selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil)
        Grid(horizontalSpacing: PolkaSpace.sm, verticalSpacing: PolkaSpace.sm) {
            GridRow {
                number("polkaPiece.ramp.from", TempoRamp.fromChoices, \.from) { $0.starting(at: $1) }
                number("polkaPiece.ramp.to", tempo.rampNumbers.toOffered, \.to) { numbers, to in
                    var next = numbers
                    next.to = to
                    return next
                }
            }
            GridRow {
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
        }
        if let run = tempo.ramp {
            PolkaTitleAndDetail(title: text.format("polkaPiece.ramp.now", String(run.laps + 1), String(tempo.percent), String(run.ramp.target)),
                                detail: text["polkaPiece.ramp.howToStop"])
        }
    }

    /// One of the ramp's numbers as a drop-down list; a choice changes the numbers kept on this iPad, at once while it runs.
    private func number(_ caption: String, _ choices: [Int], _ value: KeyPath<TempoRamp, Int>,
                        words: ((Int) -> String)? = nil, change: @escaping (TempoRamp, Int) -> TempoRamp) -> some View {
        let say = words ?? text.percent
        return PolkaDropdown(caption: text[caption], options: choices.map { PolkaOption(value: $0, title: say($0)) },
                             selection: Binding(get: { tempo.rampNumbers[keyPath: value] },
                                                set: { tempo.rampNumbers = change(tempo.rampNumbers, $0) }))
    }

    /// The piece's tempo `line` with its note's sign in the music face, one line.
    private func pieceTempo(_ line: String, note: String) -> some View {
        var shown = AttributedString(line)
        if let sign = shown.range(of: note) { shown[sign].font = PolkaType.label.music.font }
        return Text(shown).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).lineLimit(1)
    }

    /// The tempo 100 % plays at, on one line with the note it is counted in and where it comes from: «Темп пьесы: ♩ = 72
    /// · из нот», «· ваш» for one the player set, «♩ ≈ 72 · по записи» for one a recording gave (Andrei, 18.12, answer
    /// 2); nil while it is not known and for the default a piece without a tempo plays at.
    static func pieceLine(_ reading: TempoReading, text: UIText) -> String? {
        guard reading.known, reading.source != "default" else { return nil }
        return text.format("polkaPiece.speed.piece", reading.countedText, text[sourceKey(reading.source)])
    }

    /// Where the tempo comes from, in words.
    static func sourceKey(_ source: String) -> String {
        switch source {
        case "player": "polkaPiece.speed.fromPlayer"
        case "inferred": "polkaPiece.speed.inferred"
        default: "polkaPiece.speed.fromNotes"
        }
    }
}
