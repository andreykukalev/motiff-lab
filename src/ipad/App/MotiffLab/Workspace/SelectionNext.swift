import Foundation

/// «Дальше» (v1.15 plan item 1), the selection's door that moves it on by the player's own length, and «С фразы N», the
/// piece's door with nothing selected: what each offers (a pure rule over the selection, the piece's last bar and its
/// phrases) and the selection they make;  Which doors stand
/// on the shelf is `SelectionActions`'.
enum SelectionNext {
    /// Where an item leaves the selection: whole bars, by their numbers, or a span of the score (a phrase's selectable span).
    enum Target: Equatable {
        case bars(Int, Int)
        case span(Range<Double>)
    }

    /// What an item of «Дальше» does: to the next phrase or with it (by its number), on by the next bars or with them (by
    /// how many). The interface words it.
    enum Move: Equatable {
        case toPhrase(Int)
        case withPhrase(Int)
        case nextBars(Int)
        case withBars(Int)
    }

    /// An item of «Дальше»'s menu: what it does and where it goes; nil `target` where it cannot go (the piece's end).
    struct Step: Equatable {
        var move: Move
        var target: Target?
    }

    /// «Дальше»'s items and whether they stand at the piece's end, where they cannot go. The player's own length N is the
    /// bars the selection touches (Andrei 18:11Z: «фраза у каждого своя»): «Следующие N тактов» moves it on by N, «Вместе
    /// со следующими N» doubles it; within the piece's bars, so near its end they say the bars there are (E-doors-3). A
    /// selection that is a found phrase exactly moves by phrases instead: «К фразе k», «Вместе с фразой k». `lastBar` nil
    /// while the piece's bars are not known yet.
    static func steps(selection: ScoreSelection, lastBar: Int?, phrases: PiecePhrases?) -> (steps: [Step], atEnd: Bool) {
        if let phrases, let unit = phrases.unit(selected: selection) {
            let number = unit.number + 1
            guard let next = phrases.unit(number) else {
                return ([Step(move: .toPhrase(number), target: nil), Step(move: .withPhrase(number), target: nil)], true)
            }
            return ([Step(move: .toPhrase(number), target: .span(next.selectableOnset..<next.selectableEnd)),
                     Step(move: .withPhrase(number), target: .span(unit.selectableOnset..<next.selectableEnd))], false)
        }
        let length = max(1, selection.lastBar - selection.firstBar + 1)
        // E-doors-3: near the end, the bars there are; at the end, none, and the items say why.
        let more = min(length, max(0, (lastBar ?? selection.lastBar) - selection.lastBar))
        let shown = more > 0 ? more : length
        let last = selection.lastBar + more
        return ([Step(move: .nextBars(shown), target: more > 0 ? .bars(selection.lastBar + 1, last) : nil),
                 Step(move: .withBars(shown), target: more > 0 ? .bars(selection.firstBar, last) : nil)],
                more == 0 && lastBar != nil)
    }

    /// «С фразы N»: the phrase the music stands in (`tick`, the black playhead, where the player stopped this session), else
    /// the first; nil for a piece with no phrases.
    static func startPhrase(_ phrases: PiecePhrases?, at tick: Double) -> PhraseUnit? {
        guard let phrases else { return nil }
        return phrases.unit(at: tick) ?? phrases.units.first
    }
}

extension ScoreController {
    /// The shelf's arrows (`PolkaPieceSession.nextPlace`): `target` selected as a new place in place of the one there was,
    /// also where the two share notes, then brought into view as the phrases' ‹ › bring theirs (`FocusModel.step`, VIEW-15).
    /// Цикл follows the new selection as it follows any (PLAY-04). Changes the selection and the page shown.
    func select(_ target: SelectionNext.Target) async {
        let before = selectionModel.selection
        switch target {
        case let .bars(first, last): await select(request: Self.barsRequest(first, last), replaces: true)
        case let .span(span): await select(span.lowerBound, span.upperBound, replaces: true)
        }
        // E-doors-5: a passage music-core refused (past 32 bars) leaves the selection and the page as they were.
        if let selection = selectionModel.selection, selection != before { await reveal(selection.onset) }
    }
}
