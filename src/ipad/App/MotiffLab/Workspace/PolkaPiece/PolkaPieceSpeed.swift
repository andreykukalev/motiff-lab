import SwiftUI

/// What the notes add under the slider of the speed's popover (PolkaSpeedControl; brief 4.4.5, 4.4.6; canvas B-65): the
/// repeat that speeds up with each lap (TempoRamp: its switch, the lap it is on, its four numbers in PolkaRampNumbers), and the piece's tempo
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

    /// «Ускорять по кругу»: on over the place, with the lap and when the next step comes while it runs, and its numbers.
    @ViewBuilder private var ramp: some View {
        PolkaToggle(title: text["polkaPiece.ramp"], detail: Self.rampLine(tempo.ramp, text: text),
                    isOn: Binding(get: { tempo.ramp != nil }, set: { session.setRamp($0) }),
                    unavailable: PolkaNoPlaceLine.waits(selection.selection, text))
        PolkaRampNumbers(tempo: tempo, text: text)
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
        let isPdf = session.score.lines.answer?.from == .pdf
        let line = Self.pieceLine(reading, isPdf: isPdf, text: text)
        return (Text(PolkaTempoMark.line(line.tempo, PolkaType.label)).foregroundStyle(PolkaColor.ink)
            + Text(PolkaTempoMark.line(" · " + line.from, PolkaType.label)).foregroundStyle(PolkaColor.textMuted))
            .polkaText(PolkaType.label)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel(Self.spokenPieceLine(reading, isPdf: isPdf, text: text))
    }

    /// The tempo 100 % plays at in the note the meter counts, and what it rests on: «Темп пьесы: ♪ = 144» with «в нотах
    /// ♩ = 72» where the notes' mark is in longer notes, else «из нот» («из PDF» for notes read from one, #1382), «ваш» for
    /// one the player set, «по записи» for one a recording gave (Andrei, 18.12, answer 2), «в нотах не указан» for the
    /// default of a piece without a tempo.
    static func pieceLine(_ reading: TempoReading, isPdf: Bool = false, text: UIText) -> (tempo: String, from: String) {
        (text.format("polkaPiece.speed.piece", reading.countedText),
         reading.printedText.map { text.format("polkaPiece.speed.printed", $0) } ?? text[sourceKey(reading.source, isPdf: isPdf)])
    }

    /// The same for VoiceOver, which reads no note signs.
    static func spokenPieceLine(_ reading: TempoReading, isPdf: Bool = false, text: UIText) -> String {
        [text.format("polkaPiece.speed.piece", text.perMinute(reading.heard(), reading.counted)), text[sourceKey(reading.source, isPdf: isPdf)]]
            .joined(separator: ", ")
    }

    /// Where the tempo comes from, in words.
    static func sourceKey(_ source: String, isPdf: Bool) -> String {
        switch source {
        case "player": "polkaPiece.speed.fromPlayer"
        case "inferred": "polkaPiece.speed.inferred"
        case "default": "polkaPiece.speed.byDefault"
        default: isPdf ? "polkaPiece.speed.fromPdf" : "polkaPiece.speed.fromNotes"
        }
    }
}

/// The notes' speed popover made once a run ahead of its first touch (PolkaMadeAhead): its slider, switch and lists cost
/// iPadOS some 0.35 s the first time (docs/performance-baseline.md). It is made when the notes are on the screen, after
/// the piece's opening and as a rule while the sound still loads, when the speed cannot be touched yet. The percent shown is
/// any one of the range: only the parts being made counts.
struct PolkaPieceSpeedAhead: View {
    let session: PolkaPieceSession

    var body: some View {
        PolkaMadeAhead(once: .speedPopover, ready: session.score.whenRendered) {
            PolkaSpeedPopover(percent: .constant(TempoReading.percentRange.upperBound), text: session.text, range: TempoReading.percentRange,
                              reading: session.player.tempo.reading, target: nil, hint: nil, own: nil, step: nil) {
                PolkaPieceSpeed(session: session) {}
            }
        }
    }
}
