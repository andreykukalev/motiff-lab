import SwiftUI

/// «Ритм места» (canvas B-45; brief 4.6.9), opened from «Ритм»: what the app reads of the chosen place's rhythm, as
/// music-core answers it (`rhythm.place`): the bar rhythms the place repeats, each with its figure in note signs and the
/// bars that go by it, and the place's syncopations by their bars. From each the notes are one touch away («Показать в
/// нотах») and so is its rhythm without pitch (the round Play at the row's end; brief 4.6.9). It is the app's reading, so its headings are in the
/// app's colour and it says so where the notes do not stand on note values (`inferred`). Nothing is said of nothing
/// (brief 7.1 rule 19): a part with no finding has no card, no «Синкоп здесь нет», and no count of what was found. The
/// answer is PolkaRhythmFindings' (`facts`), read off the main thread, again when the place changes; the
/// panel's first frame does not wait for it.
struct PolkaRhythmFacts: View {
    @ObservedObject var findings: PolkaRhythmFindings
    @ObservedObject var alone: PolkaHeardAlone<Double>
    @ObservedObject var selection: SelectionModel
    /// Why the sound cannot act yet (it loads, or could not); nil when it can.
    let soundWaits: String?
    /// The beat the piece's pickup starts on, for the bars a figure goes by (`barsList`); nil with no pickup.
    let pickupBeat: BarBeat?
    let text: UIText
    /// From a window back to the notes, where what was touched shows.
    @Environment(\.polkaPanelLeave) private var leave

    var body: some View {
        VStack(alignment: .leading, spacing: PolkaSpace.md) {
            if let answer = findings.facts {
                if !answer.patterns.isEmpty {
                    PolkaPanelHeading(title: text["polkaPiece.rhythm.patterns"])
                    ForEach(Array(answer.patterns.enumerated()), id: \.offset) { index, pattern in
                        PolkaCard { patternRow(index + 1, pattern) }
                    }
                }
                if !answer.syncopations.isEmpty {
                    PolkaPanelHeading(title: text["polkaPiece.rhythm.syncopations"])
                    PolkaCard {
                        VStack(spacing: 0) {
                            ForEach(Array(answer.syncopations.enumerated()), id: \.offset) { index, place in
                                if index > 0 { PolkaRule(colour: PolkaColor.hair) }
                                finding(RhythmSpan(onset: place.onset, end: place.end), spoken: place.spoken) {
                                    Text(place.label).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }
                if answer.inferred, !answer.isEmpty {
                    Text(text["polkaPiece.rhythm.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: selection.selection.map { $0.onset..<$0.end }) { await findings.read() }
        .accessibilityIdentifier("ml-rhythm-facts")
    }

    /// A figure the place repeats: its number, its note signs, and the bars that go by it in numerals («1., 3., 5–8»,
    /// kit «Такты числами»); VoiceOver hears the figure in words («четверть–восьмая–восьмая»), never the signs, and
    /// the bars in music-core's words («такты 1, 3, 5–8»). It shows and sounds the first of its bars.
    @ViewBuilder
    private func patternRow(_ number: Int, _ pattern: RhythmPlaceAnswer.Pattern) -> some View {
        if let first = pattern.places.first {
            finding(first, spoken: text.format("polkaPiece.rhythm.pattern.spoken", String(number), pattern.spoken ?? "", pattern.label)) {
                HStack(alignment: .firstTextBaseline, spacing: PolkaSpace.md) {
                    Text(String(number)).polkaText(PolkaType.label).foregroundStyle(PolkaColor.textMuted)
                    VStack(alignment: .leading, spacing: PolkaSpace.xs) {
                        if let figure = pattern.figure {
                            Text(figure).polkaText(PolkaType.musicInline).foregroundStyle(PolkaColor.ink)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Text(barsList(pattern.bars, pickupBeat: pickupBeat)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// A finding's row: its words are the button that brings the notes to it, and the round Play at its end sounds its
    /// bars as their rhythm alone, once (Stop while they sound). Both a finger's size; the Play says why while the sound
    /// cannot act.
    private func finding<Label: View>(_ span: RhythmSpan, spoken: String, @ViewBuilder label: () -> Label) -> some View {
        let sounding = alone.sounding == span.onset
        let hear = text[sounding ? "polkaPiece.rhythm.stop" : "polkaPiece.rhythm.hearIt"]
        return HStack(spacing: PolkaSpace.xs) {
            Button {
                findings.showInNotes(span.onset)
                leave?.perform()
            } label: {
                label()
                    .frame(maxWidth: .infinity, minHeight: PolkaSize.touchMin, alignment: .leading)
                    .padding(PolkaSpace.sm)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(spoken)
            .accessibilityHint(text["polkaPiece.rhythm.show"])
            .help(text["polkaPiece.rhythm.show"])
            Button { findings.hear(span) } label: {
                PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.moreIcon)
                    .foregroundStyle(PolkaColor.paper)
                    .frame(width: PolkaMeasure.moreIconTile, height: PolkaMeasure.moreIconTile)
                    .background(soundWaits == nil ? PolkaColor.ink : PolkaColor.nodata, in: Circle())
                    .frame(minWidth: PolkaSize.touchMin, minHeight: PolkaSize.touchMin)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(hear)
            .accessibilityValue(spoken)
            .polkaUnavailable(soundWaits)
            .help(hear)
            .padding(.trailing, PolkaSpace.xs)
        }
    }
}
