import SwiftUI

/// «Ускорять по кругу» in the tempo's window (canvas IN-23; TempoRamp): its switch with the round it is on and the tempo that
/// comes next, and while it is on the ladder of its tempos with its two ends (PolkaTempoLadder), how much faster each step is
/// and after how many rounds. It is over the chosen place, whose repeat it turns on.
struct PolkaTempoRamp: View {
    let session: PolkaPieceSession
    let words: PolkaTempoWords
    @ObservedObject private var tempo: TempoSetting
    @ObservedObject private var selection: SelectionModel

    init(session: PolkaPieceSession, words: PolkaTempoWords) {
        self.session = session
        self.words = words
        tempo = session.player.tempo
        selection = session.score.selectionModel
    }

    private var text: UIText { session.text }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.sm) {
            toggle
            if let run = tempo.ramp {
                PolkaTempoLadder(run: run, tempo: tempo, words: words)
                PolkaTempoRampSteps(tempo: tempo, text: text)
            }
        }
    }

    private var toggle: some View {
        let line = Self.line(tempo.ramp, words)
        let waits = PolkaNoPlaceLine.waits(selection.selection, text)
        return HStack(spacing: PolkaSpace.md) {
            PolkaTitleAndDetail(title: text["polkaPiece.ramp"], detail: line.shown, enabled: waits == nil,
                                marked: PolkaTempoMark.line(line.shown, PolkaType.caption))
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            PolkaSwitch(isOn: Binding(get: { tempo.ramp != nil }, set: { session.setRamp($0) }), name: text["polkaPiece.ramp"], hint: waits ?? line.spoken)
                .fixedSize()
        }
        .frame(minHeight: PolkaSize.control)
        .disabled(waits != nil)
    }

    /// Under the ramp's name: «каждые несколько кругов чуть быстрее» while it is off, «круг 3 из 14, дальше ♪ = 115» while it
    /// runs, «круг 15, темп больше не растёт» once it holds its target.
    static func line(_ run: TempoRamp.Run?, _ words: PolkaTempoWords) -> SaidWords {
        let text = words.text
        func same(_ words: String) -> SaidWords { SaidWords(shown: words, spoken: words) }
        guard let run else { return same(text["polkaPiece.ramp.detail"]) }
        let round = String(run.laps + 1)
        guard let next = run.next else { return same(text.format("polkaPiece.ramp.holds", round)) }
        return SaidWords(shown: words.number(next), spoken: words.spokenNumber(next))
            .map { text.format("polkaPiece.ramp.now", round, String(run.ramp.laps), $0) }
    }
}

/// «На 0.05× каждые 2 круга»: the ramp's step and how often it comes, each between − and +; in two rows where one has no room.
private struct PolkaTempoRampSteps: View {
    @ObservedObject var tempo: TempoSetting
    let text: UIText

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) { step }
                Spacer(minLength: 0)
                HStack(spacing: PolkaSpace.sm) { every }
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                HStack(spacing: PolkaSpace.sm) { step }
                HStack(spacing: PolkaSpace.sm) { every }
            }
            VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                step
                every
            }
        }
    }

    @ViewBuilder private var step: some View {
        word(text["polkaPiece.ramp.by"])
        number("polkaPiece.ramp.step", TempoRamp.stepChoices, \.step, width: PolkaTempoMeasure.stepNumber) { TempoShare.text($0) + "×" }
    }

    @ViewBuilder private var every: some View {
        word(text.count("polkaPiece.ramp.each", tempo.rampNumbers.every))
        number("polkaPiece.ramp.every", TempoRamp.everyChoices, \.every, width: PolkaTempoMeasure.roundsNumber) { String($0) }
        word(text.count("polkaPiece.ramp.rounds", tempo.rampNumbers.every))
    }

    private func word(_ word: String) -> some View {
        Text(word).polkaText(PolkaType.label).foregroundStyle(PolkaColor.ink).fixedSize().accessibilityHidden(true)
    }

    /// One of the ramp's numbers, a choice less or more; it is kept on this iPad and applies at once.
    private func number<Value: Equatable>(_ name: String, _ choices: [Value], _ value: WritableKeyPath<TempoRamp, Value>, width: CGFloat,
                                          words: (Value) -> String) -> some View {
        let now = tempo.rampNumbers[keyPath: value]
        let at = choices.firstIndex(of: now) ?? 0
        return PolkaTempo(value: words(now), caption: nil, name: text[name],
                          slower: PolkaAction(title: text.format("polkaPiece.metronome.less", text[name])) { tempo.rampNumbers[keyPath: value] = choices[at - 1] },
                          faster: PolkaAction(title: text.format("polkaPiece.metronome.more", text[name])) { tempo.rampNumbers[keyPath: value] = choices[at + 1] },
                          canSlow: at > 0, canSpeed: at < choices.count - 1, look: .window(width))
    }
}
