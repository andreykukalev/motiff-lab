import Foundation

/// What the piece screen writes and says of a place by its bars (kit «Полка», «Такты числами» and «Уведомление»; canvas
/// C-03, C-05): on the screen numerals alone (`barsSpan`, with the beat the piece's pickup starts on), for VoiceOver
/// words (`barsText`), and the notices of a place that is new, cleared or longer by a bar, each with both. It holds no
/// state: the session makes it from the piece's words and beats as they stand, and shows what it makes.
struct PolkaPlaceWords {
    let text: UIText
    /// The beat the piece's pickup starts on (`BarBeats.pickupBeat`); nil with no pickup.
    let pickupBeat: Int?

    /// Bars `first`…`last` on the screen: «10–13», «3.», from the pickup «0.3–4».
    func bars(_ first: Int, _ last: Int) -> String {
        barsSpan(first, last, pickupBeat: pickupBeat)
    }

    /// The same for VoiceOver: «такты 10–13», «такт 3», «с затакта по такт 4».
    func spoken(_ first: Int, _ last: Int) -> String {
        barsText(first, last, text)
    }

    /// From bar `bar`, for VoiceOver's hint of what sounds: «с такта 9», «с затакта».
    func spokenFrom(_ bar: Int) -> String {
        bar == 0 ? text["polkaPiece.fromPickup"] : text.format("polkaPiece.fromBar", String(bar))
    }

    /// A new place (C-03): «Место: 12.», and behind its (i) that the cursor is at the start of what sounds, playing on
    /// from there if it `playing`; where what sounds starts a bar before the place (`lead`, «+1 перед местом» on), the
    /// cursor is there, and the words say what sounds: «Звучит: 9–13. Курсор в начале…» (E-leadbar-4; behaviour 4.4.3).
    func newPlace(_ first: Int, _ last: Int, lead: Int?, playing: Bool) -> PolkaSessionNotice {
        func words(_ bars: (Int, Int) -> String) -> (place: String, more: String) {
            let place = text.format("polkaPiece.newPlace", bars(first, last))
            guard let lead else { return (place, text[playing ? "polkaPiece.newPlace.more" : "polkaPiece.newPlace.more.stopped"]) }
            return (place, text.format(playing ? "polkaPiece.newPlace.more.lead" : "polkaPiece.newPlace.more.lead.stopped", bars(lead, last)))
        }
        let shown = words(bars)
        let said = words(spoken)
        return PolkaSessionNotice(text: shown.place, detail: shown.more, spoken: [said.place, said.more].joined(separator: ". "), bringsBack: true)
    }

    /// The place cleared: «Снято: 10–13», with the way back.
    func cleared(_ first: Int, _ last: Int) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text.format("polkaPiece.cleared", bars(first, last)),
                           spoken: text.format("polkaPiece.cleared", spoken(first, last)), bringsBack: true)
    }

    /// «+1 после места» added `bar` to the place that starts at `first` (C-05; behaviour 4.3.13): «Добавлен 15.» with
    /// «Убрать 15.», the place it made behind the (i); for VoiceOver «Добавлен такт 15», «Убрать такт 15».
    func added(_ bar: Int, from first: Int) -> PolkaSessionNotice {
        func words(_ bars: (Int, Int) -> String) -> (added: String, place: String, back: String) {
            (text.format("polkaPiece.added", bars(bar, bar)), text.format("polkaPiece.newPlace", bars(first, bar)),
             text.format("polkaPiece.removeBar", bars(bar, bar)))
        }
        let shown = words(bars)
        let said = words(spoken)
        return PolkaSessionNotice(text: shown.added, detail: shown.place, spoken: [said.added, said.place].joined(separator: ". "),
                                  bringsBack: true, backTitle: shown.back, backSpoken: said.back)
    }
}
