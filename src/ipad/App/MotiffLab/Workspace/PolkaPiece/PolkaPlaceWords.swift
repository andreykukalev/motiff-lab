import Foundation

/// What the piece screen says of a place (kit «Полка», «Такты числами» and «Сообщения»; canvas C-05): in a notice, of one longer by a bar
/// or with an edge moved, on the screen in numerals (`BarSpan.text`) and for VoiceOver in words, and to VoiceOver alone of one new or cleared, in
/// words (`BarSpan.words`). It holds no state: the session makes it from the piece's words, and shows what it makes.
struct PolkaPlaceWords {
    let text: UIText

    /// From bar `bar`, for VoiceOver's hint of what sounds: «с такта 9», «с затакта».
    func spokenFrom(_ bar: Int) -> String {
        bar == 0 ? text["polkaPiece.fromPickup"] : text.format("polkaPiece.fromBar", String(bar))
    }

    /// «+1 перед местом» on, for the place it sounds `bar` before (NE-27…NE-29): «+1 · с 21.», and in words «включён «+1 перед местом»,
    /// звучит с такта 21».
    func leadBar(_ bar: Int) -> (shown: String, spoken: String) {
        (text.format("polkaPiece.leadBar.shown", BarSpan(bar, bar).text), text.format("polkaPiece.leadBar.spoken", spokenFrom(bar)))
    }

    /// A new place, for VoiceOver alone, as the shelf shows it: «Место: такт 12».
    func chosen(_ place: BarSpan) -> String { text.format("polkaPiece.newPlace", place.words(text)) }

    /// The place taken off, for VoiceOver alone: «Снято: такты 10–13».
    func cleared(_ place: BarSpan) -> String { text.format("polkaPiece.cleared", place.words(text)) }

    /// An edge of the place moved by the musician (BP-08): «Место теперь 1–9» with «Вернуть 1–8», the place before the
    /// gesture's `step`; nil where the last step is another, or the gesture ended where it began.
    func moved(_ step: SelectionHistory<SelectionSpan>.Step?, to place: ScoreSelection, beats: BarBeats) -> PolkaSessionNotice? {
        guard let step, step.kind == .change, step.after == SelectionSpan(place), let before = step.before else { return nil }
        let (now, back) = (place.address(in: beats), beats.address(of: before.onset..<before.end))
        return PolkaSessionNotice(text: text.format("polkaPiece.edgeMoved", now.text), spoken: text.format("polkaPiece.edgeMoved", now.words(text)),
                                  bringsBack: true, backTitle: back.map { text.format("polkaPiece.edgeMoved.back", $0.text) },
                                  backSpoken: back.map { text.format("polkaPiece.edgeMoved.back", $0.words(text)) },
                                  made: place.onset..<place.end)
    }

    /// «+1 после места» added `bar` (C-05; behaviour 4.3.13): «Добавлен 15.» with «Убрать 15.», the `place` it made behind
    /// the (i); for VoiceOver «Добавлен такт 15», «Убрать такт 15».
    func added(_ bar: Int, place: BarSpan) -> PolkaSessionNotice {
        func words(_ written: (BarSpan) -> String) -> (added: String, place: String, back: String) {
            let one = written(BarSpan(bar, bar))
            return (text.format("polkaPiece.added", one), text.format("polkaPiece.newPlace", written(place)), text.format("polkaPiece.removeBar", one))
        }
        let shown = words(\.text)
        let said = words { $0.words(text) }
        return PolkaSessionNotice(text: shown.added, detail: shown.place, spoken: [said.added, said.place].joined(separator: ". "),
                                  bringsBack: true, backTitle: shown.back, backSpoken: said.back)
    }
}
