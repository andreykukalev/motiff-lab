import SwiftUI

/// The notes' top bar (kit rules, «Лист на пюпитре»; canvas PS-01, P-01; Andrei's answer 7 of 21.12): the way back to
/// the library, the piece's title and «Ещё» (B-102), nothing else. The title is the one of the piece's line in the
/// library (`details`), so what «Сведения о пьесе» writes while the piece is open shows at once. The notes are the
/// piece's main source, so no source is named here: a piece's recordings are chosen in «Ещё» (PolkaPieceMore), and the
/// source's button stands only on a recording's screen (PolkaRecordingHeader).
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    let landscape: Bool
    let details: PolkaPieceDetails?
    let materials: PolkaPieceMaterials
    /// Opens «Что делает касание» over the screen.
    let touches: () -> Void
    let back: () -> Void

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.score.piece?.title ?? session.piece.title,
                         back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, materials: materials, details: details?.open,
                               touches: touches, close: close)
            }
        }
    }
}
