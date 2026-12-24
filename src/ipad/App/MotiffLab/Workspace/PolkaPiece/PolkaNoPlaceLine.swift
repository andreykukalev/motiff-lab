import SwiftUI

/// «Место не выбрано» in a panel whose rows are the chosen place's (brief 7.1 rule 19; kit rules, «Работа музыканта
/// как опора»): the line, and under it «Выбрать фразу N» only while the cursor stands in one of the musician's own
/// phrases, so the panel stays open and its rows come alive; in no own phrase the line alone, for the app puts in no
/// stretch of its own (kit rules 108, «Стрелки на полке»; Andrei's answer 2 of 22.12; brief 4.3.14). The one place
/// that words «no place»: a row that waits for a place takes its reason from `waits`. Not here: the rows, which stay
/// `nodata` until there is a place.
struct PolkaNoPlaceLine: View {
    let session: PolkaPieceSession
    @ObservedObject var atCursor: PolkaPlaceAtCursor

    init(session: PolkaPieceSession) {
        self.session = session
        atCursor = session.phrases.atCursor
    }

    var body: some View {
        let text = session.text
        PolkaMissingLine(words: text["polkaPiece.strip.noPlace"],
                         action: own.map { own in PolkaAction(title: own.chooseTitle(text)) { session.phrases.choose(own) } })
            .accessibilityIdentifier("ml-no-place")
    }

    private var own: PhrasePlace? {
        guard case .place(.phrase(let own)) = atCursor.found else { return nil }
        return own
    }

    /// Why what is the place's cannot act while none is `chosen`: «Место не выбрано»; nil with a place.
    nonisolated static func waits(_ chosen: ScoreSelection?, _ text: UIText) -> String? {
        chosen == nil ? text["polkaPiece.strip.noPlace"] : nil
    }
}
