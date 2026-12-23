import SwiftUI

/// What the notes add under the slider of the speed's popover (PolkaSpeedControl; brief 4.4.5, 4.4.6; canvas B-65): the
/// repeat that speeds up with each lap (TempoRamp: its switch, the lap it is on, its four numbers), and the piece's tempo
/// in the note the meter counts with where it comes from (`pieceLine`) and «Изменить», which asks for another
/// (`changePiece`, PolkaPieceTempo). The ramp changes the player's tempo alone (TempoSetting).
struct PolkaPieceSpeed: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var tempo: TempoSetting
    @ObservedObject var selection: SelectionModel
    let changePiece: () -> Void

    init(session: PolkaPieceSession, changePiece: @escaping () -> Void) {
        self.session = session
        self.changePiece = changePiece
        tempo = session.player.tempo
        selection = session.score.selectionModel
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            PolkaRule()
            ramp
            if let reading = tempo.reading, reading.known {
                PolkaRule()
                HStack(spacing: PolkaSpace.md) {
                    pieceTempo(reading)
                    Spacer(minLength: 0)
                    Button(text["polkaPiece.speed.change"], action: changePiece).buttonStyle(.polka(.normal, place: .panel))
                        .fixedSize()
                        .accessibilityLabel(text["polkaPiece.pieceTempo"])
                        .accessibilityInputLabels([text["polkaPiece.speed.change"], text["polkaPiece.pieceTempo"]])
                }
            }
        }
    }

    /// «Ускорять по кругу»: on over the place, with the lap and when the next step comes while it runs, and its numbers,
    /// in one row where they fit, else in two, and at a large text one under another, so none is cut.
    @ViewBuilder private var ramp: some View {
        PolkaToggle(title: text["polkaPiece.ramp"], detail: Self.rampLine(tempo.ramp, text: text),
                    isOn: Binding(get: { tempo.ramp != nil }, set: { session.setRamp($0) }),
                    unavailable: PolkaNoPlaceLine.waits(selection.selection, text))
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                bounds
                pacing
            }
            Grid(horizontalSpacing: PolkaSpace.sm, verticalSpacing: PolkaSpace.sm) {
                GridRow { bounds }
                GridRow { pacing }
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

    /// Under the ramp's name: «сейчас круг 3, быстрее после 4-го» while it runs, «сейчас круг 13, скорость больше не
    /// растёт» once it holds its target, and that it turns the repeat on while it is off.
    static func rampLine(_ run: TempoRamp.Run?, text: UIText) -> String {
        guard let run else { return text["polkaPiece.ramp.detail"] }
        let lap = String(run.laps + 1)
        guard let next = run.nextStep else { return text.format("polkaPiece.ramp.holds", lap) }
        return text.format("polkaPiece.ramp.now", lap, String(next))
    }

    /// The piece's tempo: its line, and after it, muted, the notes' own mark or where the tempo comes from.
    private func pieceTempo(_ reading: TempoReading) -> some View {
        let line = Self.pieceLine(reading, text: text)
        return (Text(PolkaTempoMark.line(line.tempo, PolkaType.label)).foregroundStyle(PolkaColor.ink)
            + Text(PolkaTempoMark.line(" · " + line.from, PolkaType.label)).foregroundStyle(PolkaColor.textMuted))
            .polkaText(PolkaType.label)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Self.spokenPieceLine(reading, text: text))
    }

    /// The tempo 100 % plays at in the note the meter counts, and what it rests on: «Темп пьесы: ♪ = 144» with «в нотах
    /// ♩ = 72» where the notes' mark is in longer notes, else «из нот», «ваш» for one the player set, «по записи» for one a
    /// recording gave (Andrei, 18.12, answer 2), «в нотах не указан» for the default of a piece without a tempo.
    static func pieceLine(_ reading: TempoReading, text: UIText) -> (tempo: String, from: String) {
        (text.format("polkaPiece.speed.piece", reading.countedText),
         reading.printedText.map { text.format("polkaPiece.speed.printed", $0) } ?? text[sourceKey(reading.source)])
    }

    /// The same for VoiceOver, which reads no note signs.
    static func spokenPieceLine(_ reading: TempoReading, text: UIText) -> String {
        [text.format("polkaPiece.speed.piece", text.perMinute(reading.heard(), reading.counted)), text[sourceKey(reading.source)]]
            .joined(separator: ", ")
    }

    /// Where the tempo comes from, in words.
    static func sourceKey(_ source: String) -> String {
        switch source {
        case "player": "polkaPiece.speed.fromPlayer"
        case "inferred": "polkaPiece.speed.inferred"
        case "default": "polkaPiece.speed.byDefault"
        default: "polkaPiece.speed.fromNotes"
        }
    }
}
