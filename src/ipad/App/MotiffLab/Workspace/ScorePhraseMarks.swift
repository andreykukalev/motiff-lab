import Foundation

/// The phrases' marks on the score (the phrases spec, v1.2, decision 1 and «Polish of option A»): at each phrase's start a
/// breath mark and its number, at a section's start its boxed letter, which the page draws (`phraseMarks`,
/// `Scripts/score/ipad-page/page-phrases.ts`) with what a screen reader says of each. A tap on a number selects its whole
/// phrase, a tap on a letter its section (at most 32 bars, as the Contents' chips select it), each a new selection in place
/// of the one there was, with «Вернуть»; the marks themselves never change the selection. Their editing is not here. They
/// stand only on the piece's working notes, where they are edited: none on a draft's view or other Notes shown over the
/// piece (`OpenPiece.shownOnly`; the lead's decision, v1.2 i-2 review 1). Their hold and drag: ScorePhraseEdits.swift.
/// In focus each phrase's motifs are small commas on the card (decision 2); a tap on one selects the motif, which Expand
/// then loops as it loops any selection. A phrase with a place the player worked at in its bars has a quiet dot at its
/// number (v1.16 path memory, `workedPlaces`): «вы здесь работали», never «выучено»; none in concert mode (score.css).
extension ScoreController {
    /// The marks for the page: each phrase's number, start, whether it is the player's own and, moved from a found start,
    /// where that was found, and its motifs' starts; each section's letter at its start, with their labels («Фраза 2, с такта 4,
    /// доля 3, начинается после половинной каденции», «Мотив 2 фразы 3, такты 5–6»); the beats with their bar and beat and
    /// the words a dragged mark's caption is written in; whether a place the player worked at meets the phrase ("worked");
    /// none on a view only shown.
    var phraseMarks: [String: Any] {
        let phrases = piece?.shownOnly == false ? selectionModel.phrases : nil
        let worked = workedPlaces?() ?? []
        let numbers = (phrases?.units ?? []).map { unit -> [String: Any] in
            let workedHere = worked.contains { $0.overlaps(unit.onset..<unit.end) }
            let said = text.format("phrases.markLabel", String(unit.number), String(unit.startBar), String(unit.startBeat), unit.why)
            // VoiceOver says the dot too.
            let label = workedHere ? text.format("phrases.markWorked", said) : said
            var mark: [String: Any] = ["number": unit.number, "tick": unit.onset, "own": unit.own, "label": label]
            if let found = unit.found { mark["found"] = found.at }
            if workedHere { mark["worked"] = true }
            mark["motifs"] = unit.motifs.enumerated().map { index, motif -> [String: Any] in
                let label = text.format("phrases.motifLabel", String(index + 1), String(unit.number), barsText(motif.firstBar, motif.lastBar, text))
                return ["tick": motif.onset, "label": label]
            }
            return mark
        }
        let letters = (phrases?.sections ?? []).map { section -> [String: Any] in
            let label = text.format("phrases.sectionLabel", section.label, barsText(section.firstBar, section.lastBar, text))
            return ["id": section.id, "tick": section.onset, "letter": section.label, "label": label]
        }
        let places = barBeats.marks.map { ["at": $0.at, "bar": $0.place.bar, "beat": $0.place.beat] as [String: Any] }
        return ["phrases": numbers, "sections": letters, "places": places, "caption": text["phrases.dragCaption"]]
    }

    /// A phrase's number tapped: the whole phrase, its selectable span, selected in place of the selection there was.
    func pickPhrase(_ number: Int) {
        guard let unit = selectionModel.phrases?.unit(number) else { return }
        Task { await select(unit.selectableOnset, unit.selectableEnd, replaces: true) }
    }

    /// A motif's comma tapped on the card in focus (decision 2): the motif (its place in its phrase, from 1) selected in
    /// place of the selection there was, as a number's tap selects its phrase; Expand loops what is selected.
    func pickMotif(_ number: Int, of phrase: Int) {
        guard let motifs = selectionModel.phrases?.unit(phrase)?.motifs, motifs.indices.contains(number - 1) else { return }
        let motif = motifs[number - 1]
        Task { await select(motif.onset, motif.end, replaces: true) }
    }

    /// A section's letter tapped: the section, as far as a selection holds it, selected in place of the one there was.
    func pickSection(_ id: String) {
        guard let section = selectionModel.phrases?.sections.first(where: { $0.id == id }) else { return }
        Task { await select(section.selectableOnset, section.selectableEnd, replaces: true) }
    }
}
