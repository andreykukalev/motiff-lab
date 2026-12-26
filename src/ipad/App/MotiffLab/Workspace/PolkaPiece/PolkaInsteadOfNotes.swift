import SwiftUI

/// What stands over the notes in their place and its top bar, by what the screen's `PolkaPlacesBeside` shows: two phrases
/// (PolkaPieceCompare), two places of a label (PolkaPieceLabelCompare) or the whole piece (PolkaWholePiece). The notes'
/// own view stays under it.
struct PolkaInsteadOfNotes: View {
    let shown: PolkaPlacesBeside.Shown
    let beside: PolkaPlacesBeside
    let session: PolkaPieceSession
    let links: PolkaLabelLinks?
    /// The iPad is on its side.
    let landscape: Bool

    var body: some View {
        switch shown {
        case .phrases(let places):
            PolkaPieceCompare(session: session, places: places)
        case .labelled(let pair):
            if let links {
                PolkaPieceLabelCompare(session: session, pair: pair, catalogue: links.catalogue,
                                       choose: { beside.choose($0, of: pair, links, in: session) }, open: { beside.open($0, of: pair, links, in: session) })
            }
        case .whole:
            PolkaPanelsReader(panels: session.tools.panels) { PolkaWholePiece(session: session, picture: beside.picture, landscape: landscape, away: $0, toNotes: toNotes) }
                .polkaOnPage()
        }
    }

    /// The top bar over it, with the way back: to the notes of the piece called `title`, or to the label's list.
    @ViewBuilder func header(title: String) -> some View {
        switch shown {
        case .phrases(let places): PolkaPieceCompare.header(places, piece: title, text: session.text, back: toNotes)
        case .labelled(let pair): PolkaPieceLabelCompare.header(pair, text: session.text) { links?.list(pair.label) }
        case .whole: PolkaWholePiece.header(piece: title, text: session.text, back: toNotes)
        }
    }

    /// The notes show again (`PolkaPlacesBeside.leave`). Changes the screen's `shown` and, from the whole piece, the transport.
    private func toNotes() { beside.leave(in: session) }
}
