import Foundation

/// The signs of the musician's own phrases on the sheet (kit «Полка», «Знак своей фразы» and «Части фразы»; decision
/// record 0043): at each phrase's start its number by hand with its name, at its end a breath comma, at a part's boundary
/// a short stroke and, on the chosen phrase alone, its parts' letters, which the page draws (`phraseMarks`,
/// `Scripts/score/ipad-page/page-phrases.ts`) with what a screen reader says of each. A tap on a number selects its
/// whole phrase, a tap on a letter its part, each a new place in place of the one there was; the signs themselves never
/// change the selection. They stand only on the piece's working notes, where they are edited: none on a draft's view or
/// other Notes shown over the piece (`OpenPiece.shownOnly`). While the pencil's boundary tool is on (`phraseTool`) the
/// page shows the boundaries to tap and drag instead (ScorePhraseEdits.swift); the piece's end, which the page is told
/// with the signs, is its last stop: a boundary there closes the last phrase.
extension ScoreController {
    /// The signs for the page: each phrase's number, start, end and name with its label («Фраза 2, такты 5–8»), its
    /// parts with their letters and labels; `end`, where the piece ends (`PiecePhrases.pieceEnd`); with the boundary
    /// tool on, `tool`, the bars' starts with their printed numbers (a dragged boundary's words) and a boundary's
    /// label; none on a view only shown.
    var phraseMarks: [String: Any] {
        let phrases = piece?.shownOnly == false ? selectionModel.phrases : nil
        let numbers = (phrases?.units ?? []).map { unit -> [String: Any] in
            var mark: [String: Any] = ["number": unit.number, "tick": unit.onset, "end": unit.end,
                                       "label": PhrasePlace(unit: unit).spoken(in: barBeats, text)]
            if !unit.name.isEmpty { mark["name"] = unit.name }
            if !unit.parts.isEmpty {
                mark["parts"] = unit.parts.map { part -> [String: Any] in
                    ["index": part.index, "letter": part.letter, "tick": part.onset,
                     "label": PhrasePlace(unit: unit, part: part).spoken(in: barBeats, text)]
                }
            }
            return mark
        }
        var marks: [String: Any] = ["phrases": numbers]
        if let end = phrases?.pieceEnd { marks["end"] = end }
        guard phraseTool else { return marks }
        return marks.merging(["tool": true, "bars": Self.barStarts(barBeats), "boundary": text["polkaPiece.pencil.boundary"]]) { $1 }
    }

    /// Each bar's start with its printed number, in time order: the first beat the piece's beats hold of each bar.
    nonisolated static func barStarts(_ beats: BarBeats) -> [[String: Any]] {
        var starts: [[String: Any]] = []
        var last: Int?
        for mark in beats.marks where mark.place.bar != last {
            starts.append(["at": mark.at, "bar": mark.place.bar])
            last = mark.place.bar
        }
        return starts
    }

    /// A phrase's number tapped: the whole phrase, its selectable span, selected in place of the selection there was.
    func pickPhrase(_ number: Int) {
        pick(selectionModel.phrases?.place(phrase: number, part: nil))
    }

    /// A part's letter tapped: the part of phrase `number` at `index`, selected in place of the selection there was.
    func pickPart(_ index: Int, of number: Int) {
        pick(selectionModel.phrases?.place(phrase: number, part: index))
    }

    /// An own phrase or part chosen as the place, a new place in place of the one there was.
    func pick(_ place: PhrasePlace?) {
        guard let span = place?.span else { return }
        Task { await select(span.lowerBound, span.upperBound, replaces: true) }
    }
}
