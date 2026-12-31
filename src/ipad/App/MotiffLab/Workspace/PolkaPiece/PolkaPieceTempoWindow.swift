import SwiftUI

/// The tempo's window (kit of 29.12, «Темп»; canvas IN-22, IN-23), `size.speed-popover` wide or as wide as the screen leaves room
/// for: the number that sounds large with its share between −1 and +1; the slider with the piece's own tempo marked; five ready
/// shares over the tempos they come to; the piece's own tempo (PolkaPieceOwnTempo) and «Ускорять по кругу» (PolkaTempoRamp).
/// The last two are of the piece's notes (`session`), and the draft's sheet has neither. Every change is heard at once.
struct PolkaPieceTempoWindow: View {
    let text: UIText
    @ObservedObject var tempo: TempoSetting
    let session: PolkaPieceSession?
    @Environment(\.polkaPopoverWidth) private var room
    @Environment(\.dynamicTypeSize) private var typeSize

    private var words: PolkaTempoWords { PolkaTempoWords(text, tempo.reading) }

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            number
            slider
            presets
            if let session {
                if let reading = tempo.reading, reading.known {
                    PolkaRule()
                    PolkaPieceOwnTempo(reading: reading, text: text, set: session.score.setPieceTempo)
                }
                PolkaRule()
                PolkaTempoRamp(session: session, words: words)
            }
        }
        .padding(PolkaSpace.sm)
        .frame(width: min(PolkaSize.speedPopover - 2 * PolkaSpace.sm, room ?? .infinity), alignment: .leading)
    }

    // MARK: - The tempo that sounds

    @ViewBuilder private var number: some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: PolkaSpace.sm) {
                sounding
                HStack {
                    fineStep(up: false)
                    Spacer(minLength: PolkaSpace.sm)
                    fineStep(up: true)
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            HStack(spacing: PolkaSpace.sm) {
                fineStep(up: false)
                sounding.frame(maxWidth: .infinity)
                fineStep(up: true)
            }
        }
    }

    private var sounding: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: PolkaSpace.lg) { numberAndShare }
            VStack(spacing: PolkaSpace.xs) { numberAndShare }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text["polkaPiece.tempo.name"])
        .accessibilityValue(words.spoken(tempo.share))
    }

    @ViewBuilder private var numberAndShare: some View {
        Text(PolkaTempoMark.line(words.number(tempo.share), PolkaType.speedValue)).polkaText(PolkaType.speedValue).monospacedDigit()
            .foregroundStyle(PolkaColor.ink)
            .fixedSize()
        if let share = words.share(tempo.share) {
            HStack(spacing: PolkaSpace.xs) {
                PolkaIcon(.stopwatch, size: PolkaMeasure.iconSmall)
                Text(share).polkaText(PolkaType.tempoShare.sized(PolkaTempoMeasure.number)).monospacedDigit().fixedSize()
            }
            .foregroundStyle(PolkaColor.textMuted)
        }
    }

    /// −1 or +1: a beat a minute, on while it is held.
    private func fineStep(up: Bool) -> some View {
        let can = up ? tempo.share < TempoShare.range.upperBound : tempo.share > TempoShare.range.lowerBound
        let title = (up ? "+" : "−") + String(PolkaBehavior.tempoFineStep)
        return PolkaHeldStep(look: PolkaPressStyle(cornerRadius: PolkaRadius.md)) { tempo.share = tempo.moved(up: up) } label: {
            Text(title).polkaText(PolkaType.label).monospacedDigit().fixedSize()
                .frame(minWidth: PolkaTempoMeasure.windowStep, minHeight: PolkaSize.control)
        }
        .overlay {
            RoundedRectangle(cornerRadius: PolkaRadius.md)
                .strokeBorder(can ? PolkaColor.controlBorder : PolkaColor.hair, lineWidth: PolkaMeasure.controlBorderWidth)
                .allowsHitTesting(false)
        }
        .disabled(!can)
        .accessibilityLabel(text[up ? "polkaPiece.tempo.beatMore" : "polkaPiece.tempo.beatLess"])
        .accessibilityInputLabels([title, text[up ? "polkaPiece.faster" : "polkaPiece.slower"]])
    }

    private var slider: some View {
        PolkaTempoSlider(name: text["polkaPiece.tempo.name"], range: TempoShare.range,
                         value: Binding(get: { tempo.share }, set: { tempo.share = tempo.rounded($0) }),
                         whole: TempoShare.whole, wholeWords: text.format("polkaPiece.tempo.whole", words.beats(TempoShare.whole)),
                         ends: (words.end(TempoShare.range.lowerBound), words.end(TempoShare.range.upperBound)),
                         spoken: words.spoken(tempo.share)) { tempo.share = tempo.stepped(up: $0) }
    }

    /// The five ready shares; the one whose tempo sounds is chosen, though a slider came to it by a hair more or less.
    private var presets: some View {
        let shares = PolkaBehavior.tempoPresets
        return PolkaPresets(name: text["polkaPiece.tempo.presets"], options: shares.map { share in
            PolkaOption(value: share, title: TempoShare.text(share) + "×", spoken: words.spokenPreset(share),
                        detail: tempo.reading?.known == true ? words.beats(share) : nil)
        }, selection: Binding(get: { shares.first { words.beats($0) == words.beats(tempo.share) } ?? tempo.share }, set: { tempo.share = $0 }))
    }
}
