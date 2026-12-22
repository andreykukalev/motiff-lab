import Foundation

/// The marks of the musician's own phrases on the score (decision record 0043; the signs of «Полка» come with the
/// phrases' stage): at each phrase's start a breath mark and its number, at a section's start its boxed letter, which the
/// page draws (`phraseMarks`, `Scripts/score/ipad-page/page-phrases.ts`) with what a screen reader says of each. A tap on
/// a number selects its whole phrase, a tap on a letter its section (at most 32 bars), each a new selection in place of
/// the one there was, with «Вернуть»; the marks themselves never change the selection. Their editing is not here. They
/// stand only on the piece's working notes, where they are edited: none on a draft's view or other Notes shown over the
/// piece (`OpenPiece.shownOnly`). Their drag: ScorePhraseEdits.swift. A phrase with a place the player worked at in its
/// bars has a quiet dot at its number (v1.16 path memory, `workedPlaces`): «вы здесь работали», never «выучено».
extension ScoreController {
    /// The marks for the page: each phrase's number and start, all the musician's own; each section's letter at its start,
    /// with their labels («Фраза 2, с такта 4, доля 3»); the beats with their bar and beat and the words a dragged mark's
    /// caption is written in; whether a place the player worked at meets the phrase ("worked"); none on a view only shown.
    var phraseMarks: [String: Any] {
        let phrases = piece?.shownOnly == false ? selectionModel.phrases : nil
        let worked = workedPlaces?() ?? []
        let numbers = (phrases?.units ?? []).map { unit -> [String: Any] in
            let workedHere = worked.contains { $0.overlaps(unit.onset..<unit.end) }
            let said = text.format("phrases.markLabel", String(unit.number), String(unit.startBar), String(unit.startBeat))
            // VoiceOver says the dot too.
            let label = workedHere ? text.format("phrases.markWorked", said) : said
            var mark: [String: Any] = ["number": unit.number, "tick": unit.onset, "own": true, "label": label, "motifs": [[String: Any]]()]
            if workedHere { mark["worked"] = true }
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

    /// A section's letter tapped: the section, as far as a selection holds it, selected in place of the one there was.
    func pickSection(_ id: String) {
        guard let section = selectionModel.phrases?.sections.first(where: { $0.id == id }) else { return }
        Task { await select(section.selectableOnset, section.selectableEnd, replaces: true) }
    }
}
