import SwiftUI

/// «Ритм места» (canvas B-45; brief 4.6.9), opened from «Ритм»: what the app reads of the chosen place's rhythm, as
/// music-core answers it (`rhythm.place`): the bar rhythms the place repeats, each with its figure in note signs and the
/// bars that go by it, and the place's syncopations by their bars, or that there are none. From each the notes are one touch away («Показать в
/// нотах») and so is its rhythm without pitch (the round Play at the row's end; brief 4.6.9). It is the app's reading, and it says so where
/// the notes do not stand on note values (`inferred`). The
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
                let ground: PolkaGround = answer.inferred ? .assumed : .determined
                if !answer.patterns.isEmpty { patterns(answer.patterns, ground) }
                syncopations(answer.syncopations, ground)
                if answer.inferred {
                    Text(text["polkaPiece.rhythm.inferred"]).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.app)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .task(id: selection.selection.map { $0.onset..<$0.end }) { await findings.read() }
        .accessibilityIdentifier("ml-rhythm-facts")
    }

    /// A part of the reading under its name: what it comes to in a sentence, and its findings.
    private func card<Findings: View>(_ title: String, _ lead: String?, _ ground: PolkaGround, more: String? = nil, @ViewBuilder findings: () -> Findings) -> some View {
        PolkaStripeCard(ground: ground) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: PolkaSpace.sm) {
                    PolkaCardTitle(title: text[title], ground: ground)
                    if let lead { Text(lead).polkaText(PolkaType.lead).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true) }
                    if let more { Text(more).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink).fixedSize(horizontal: false, vertical: true) }
                }
                .padding(.horizontal, PolkaSpace.md)
                .padding(.vertical, PolkaSpace.md)
                findings()
            }
        }
    }

    /// «В этом месте два ритмических рисунка.», the number in words as B-45 writes it.
    nonisolated static func patternsHere(_ count: Int, _ text: UIText) -> String {
        let words = NumberFormatter()
        words.numberStyle = .spellOut
        words.locale = Locale(identifier: text.language)
        let number = words.string(from: NSNumber(value: count)) ?? String(count)
        return text.format("polkaPiece.rhythm.patterns.here.\(UIText.pluralForm(text.language, count))", number)
    }

    private func patterns(_ patterns: [RhythmPlaceAnswer.Pattern], _ ground: PolkaGround) -> some View {
        card("polkaPiece.rhythm.patterns", Self.patternsHere(patterns.count, text), ground) {
            ForEach(Array(patterns.enumerated()), id: \.offset) { index, pattern in
                PolkaRule(colour: PolkaColor.line)
                patternRow(index + 1, pattern)
            }
        }
    }

    @ViewBuilder private func syncopations(_ found: [RhythmPlaceAnswer.Syncopation], _ ground: PolkaGround) -> some View {
        if found.isEmpty {
            card("polkaPiece.rhythm.syncopations", text["polkaPiece.rhythm.syncopations.none"], ground, more: text["polkaPiece.rhythm.syncopations.none.why"]) { EmptyView() }
        } else {
            card("polkaPiece.rhythm.syncopations", nil, ground) {
                ForEach(Array(found.enumerated()), id: \.offset) { _, place in
                    PolkaRule(colour: PolkaColor.line)
                    finding(RhythmSpan(onset: place.onset, end: place.end), spoken: place.spoken) {
                        Text(place.label).polkaText(PolkaType.body).foregroundStyle(PolkaColor.ink)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    /// A figure the place repeats: its number, its note signs, and the bars that go by it in numerals («1., 3., 5–8»,
    /// kit «Такты числами»); VoiceOver hears the figure in words («четверть–восьмая–восьмая»), never the signs, and
    /// the bars in music-core's words («такты 1, 3, 5–8»). It shows and sounds the first of its bars.
    @ViewBuilder
    private func patternRow(_ number: Int, _ pattern: RhythmPlaceAnswer.Pattern) -> some View {
        if let first = pattern.places.first {
            finding(first, spoken: text.format("polkaPiece.rhythm.pattern.spoken", String(number), pattern.spoken ?? "", pattern.label)) {
                HStack(spacing: PolkaSpace.md) {
                    Self.number(number)
                    if let figure = pattern.figure {
                        Text(figure).polkaText(PolkaType.musicInline.sized(PolkaToolMeasure.figureSigns)).foregroundStyle(PolkaColor.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: PolkaToolMeasure.figure, alignment: .leading)
                    }
                    Text(barsList(pattern.bars, pickupBeat: pickupBeat)).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The first figure's number on `app`, the others' in its frame.
    private static func number(_ number: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: PolkaRadius.xs)
        return Text(String(number)).polkaText(PolkaType.labelSm)
            .foregroundStyle(number == 1 ? PolkaColor.onInk : PolkaColor.app)
            .frame(minWidth: PolkaToolMeasure.figureNumber, minHeight: PolkaToolMeasure.figureNumber)
            .background(number == 1 ? PolkaColor.app : PolkaColor.raised, in: shape)
            .overlay { shape.strokeBorder(PolkaColor.app, lineWidth: PolkaMeasure.selectedBorder) }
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
                leave?()
            } label: {
                label()
                    .frame(maxWidth: .infinity, minHeight: PolkaToolMeasure.choice, alignment: .leading)
                    .padding(.leading, PolkaSpace.sm)
            }
            .buttonStyle(PolkaPressStyle(cornerRadius: PolkaRadius.md))
            .accessibilityLabel(spoken)
            .accessibilityHint(text["polkaPiece.rhythm.show"])
            .help(text["polkaPiece.rhythm.show"])
            Button { findings.hear(span) } label: {
                PolkaIcon(sounding ? .pause : .play, size: PolkaMeasure.moreIcon)
                    .foregroundStyle(PolkaColor.onInk)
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
