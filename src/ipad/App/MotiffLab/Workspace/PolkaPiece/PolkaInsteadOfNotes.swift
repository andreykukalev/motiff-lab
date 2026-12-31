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
    /// The screen's panel: the whole piece opens its own.
    @Binding var open: PolkaOpenPanel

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
            PolkaPanelsReader(panels: session.tools.panels) { away in
                PolkaWholePiece(session: session, picture: beside.picture, landscape: landscape, away: away) { beside.leave(at: $0, in: session) }
                    // It has no strip: what the screen has to say stands over its foot, as over the lanes'.
                    .overlay(alignment: .bottom) {
                        if !away { PolkaPieceLine(session: session, under: .window, labelling: false).padding(.bottom, PolkaSpace.sm).polkaCatches() }
                    }
            }
            .polkaOnPage()
        }
    }

    /// The top bar over it, whose × shows the notes of the piece called `title`.
    @ViewBuilder func header(title: String) -> some View {
        switch shown {
        case .phrases(let places): PolkaPieceCompare.header(places, piece: title, text: session.text, close: toNotes)
        case .labelled(let pair): PolkaPieceLabelCompare.header(pair, text: session.text, close: toNotes)
        case .whole:
            let structure = open.shown == .structure || open.shown == .playNow
            PolkaWholePiece.header(piece: title, text: session.text, open: structure, structure: {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                open.shown = structure ? nil : .structure
            }, close: toNotes)
        }
    }

    /// The notes show again (`PolkaPlacesBeside.leave`). Changes the screen's `shown` and, from the whole piece, the transport.
    private func toNotes() { beside.leave(in: session) }
}
