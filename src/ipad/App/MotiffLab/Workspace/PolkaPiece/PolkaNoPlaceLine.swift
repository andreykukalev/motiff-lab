import SwiftUI

/// «Место не выбрано» in a panel whose rows are the chosen place's (brief 7.1 rule 19; kit rules, «Работа музыканта
/// как опора»): the line, and under it «Выбрать такт, где курсор», the button for the double tap on a bar, so the
/// panel stays open and its rows come alive. The one place that words «no place»: a row that waits for a place takes
/// its reason from `waits`. Not here: the rows, which stay `nodata` until there is a place.
struct PolkaNoPlaceLine: View {
    let session: PolkaPieceSession

    var body: some View {
        PolkaMissingLine(words: session.text["polkaPiece.strip.noPlace"],
                         action: PolkaAction(title: session.text["polkaPiece.notes.chooseBar"], perform: session.chooseSoundBar))
            .accessibilityIdentifier("ml-no-place")
    }

    /// Why what is the place's cannot act while none is `chosen`: «Место не выбрано»; nil with a place.
    nonisolated static func waits(_ chosen: ScoreSelection?, _ text: UIText) -> String? {
        chosen == nil ? text["polkaPiece.strip.noPlace"] : nil
    }
}
