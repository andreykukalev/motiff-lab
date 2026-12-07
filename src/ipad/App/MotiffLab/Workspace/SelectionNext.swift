import Foundation

/// «Дальше» (v1.15 plan item 1), the selection's door that moves it on by the player's own length, and «С фразы N», the
/// piece's door with nothing selected: what each offers (a pure rule over the selection, the piece's last bar and its
/// phrases) and the selection they make. Which doors stand on the shelf is `SelectionActions`'.
enum SelectionNext {
    /// Where an item leaves the selection: whole bars, by their numbers, or a span of the score (a phrase's selectable span).
    enum Target: Equatable {
        case bars(Int, Int)
        case span(Range<Double>)
    }

    /// An item of «Дальше»'s menu: its words and where it goes; nil `target` where it cannot go (the piece's end).
    struct Item: Equatable {
        var words: String
        var target: Target?
    }

    /// «Дальше»'s items and, where they cannot go, why. The player's own length N is the bars the selection touches (Andrei
    /// 18:11Z: «фраза у каждого своя»): «Следующие N тактов» moves it on by N, «Вместе со следующими N» doubles it; within
    /// the piece's bars, so near its end they say the bars there are (E-doors-3). A selection that is a found phrase exactly
    /// moves by phrases instead: «К фразе k», «Вместе с фразой k». `lastBar` nil while the piece's bars are not known yet.
    static func items(selection: ScoreSelection, lastBar: Int?, phrases: PiecePhrases?, text: UIText) -> (items: [Item], why: String?) {
        if let phrases, let unit = phrases.unit(selected: selection) {
            let number = unit.number + 1
            guard let next = phrases.unit(number) else {
                return ([Item(words: text.format("doors.toPhrase", String(number)), target: nil),
                         Item(words: text.format("doors.withPhrase", String(number)), target: nil)], text["doors.atEnd"])
            }
            return ([Item(words: text.format("doors.toPhrase", String(number)), target: .span(next.selectableOnset..<next.selectableEnd)),
                     Item(words: text.format("doors.withPhrase", String(number)), target: .span(unit.selectableOnset..<next.selectableEnd))], nil)
        }
        let length = max(1, selection.lastBar - selection.firstBar + 1)
        // E-doors-3: near the end, the bars there are; at the end, none, and the items say why.
        let more = min(length, max(0, (lastBar ?? selection.lastBar) - selection.lastBar))
        let shown = more > 0 ? more : length
        let last = selection.lastBar + more
        return ([Item(words: bars("doors.nextBar", "doors.nextBars", shown, text), target: more > 0 ? .bars(selection.lastBar + 1, last) : nil),
                 Item(words: bars("doors.withBar", "doors.withBars", shown, text), target: more > 0 ? .bars(selection.firstBar, last) : nil)],
                more > 0 || lastBar == nil ? nil : text["doors.atEnd"])
    }

    /// One bar has its own words, with no number; any other count is counted. Russian's plural form «one» also stands for
    /// 21, 31…, so it carries the number («Следующий 21 такт») and is never the one-bar text (review of v1.15 doors).
    private static func bars(_ single: String, _ counted: String, _ number: Int, _ text: UIText) -> String {
        number == 1 ? text[single] : text.count(counted, number)
    }

    /// «С фразы N»: the phrase the music stands in (`tick`, the black playhead, where the player stopped this session), else
    /// the first; nil for a piece with no phrases.
    static func startPhrase(_ phrases: PiecePhrases?, at tick: Double) -> PhraseUnit? {
        guard let phrases else { return nil }
        return phrases.unit(at: tick) ?? phrases.units.first
    }
}

extension ScoreController {
    /// «Дальше» or «С фразы N» (v1.15): `target` selected in place of the selection, then brought into view as the phrases'
    /// ‹ › bring theirs (`FocusModel.step`, VIEW-15). Цикл follows the new selection as it follows any (PLAY-04). Changes the
    /// selection and the page shown.
    func select(_ target: SelectionNext.Target) async {
        let before = selectionModel.selection
        switch target {
        case let .bars(first, last): await select(request: Self.barsRequest(first, last))
        case let .span(span): await select(span.lowerBound, span.upperBound)
        }
        // E-doors-5: a passage music-core refused (past 32 bars) leaves the selection and the page as they were.
        if let selection = selectionModel.selection, selection != before { await reveal(selection.onset) }
    }
}
