import SwiftUI

/// «Место не выбрано» in a panel whose rows are the chosen place's (brief 7.1 rule 19; kit rules, «Работа музыканта
/// как опора»), where the tools took no line by themselves (PolkaToolsLine: the notes sound, or the place was taken off with the panel
/// open): the line, and under it what there is at the cursor, «Выбрать фразу N» or «Выбрать строку 6–12», so the panel stays
/// open and its rows come alive; the line alone where there is nothing. The one place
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
                         action: offer)
            .accessibilityIdentifier("ml-no-place")
    }

    private var offer: PolkaAction? {
        switch atCursor.found {
        case .place(.phrase(let own)):
            return PolkaAction(title: own.chooseTitle(session.text)) { session.phrases.choose(own) }
        case .place(.line(let ticks)):
            guard let bars = session.player.barBeats.address(of: ticks) else { return nil }
            return PolkaAction(title: session.text.format("polkaPiece.chooseLine", bars.text)) { session.offers.noPlace.choose(ticks) }
        case .reading, .nothing:
            return nil
        }
    }

    /// Why what is the place's cannot act while none is `chosen`: «Место не выбрано»; nil with a place.
    nonisolated static func waits(_ chosen: ScoreSelection?, _ text: UIText) -> String? {
        chosen == nil ? text["polkaPiece.strip.noPlace"] : nil
    }
}
