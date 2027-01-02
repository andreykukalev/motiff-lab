import SwiftUI

/// The screen's foot over the shelf: the piece's map (PolkaPieceMap), and on its line what is told (PolkaPieceLine), which stands over the
/// pencil's panel while that is open (PolkaPencilHand).
struct PolkaPieceFoot: View {
    let session: PolkaPieceSession
    /// The library's labels, for a label's walk (PolkaPieceLine).
    let links: PolkaLabelLinks?
    /// The place's popover is open over the middle of the shelf.
    let popover: Bool
    /// «Метка приёма» is open (PolkaPieceLine).
    let labelling: Bool

    var body: some View {
        PolkaPieceMap(session: session)
            .overlay(alignment: .bottom) {
                PolkaOverPencil(panel: session.score.stylus.panel) { over in
                    PolkaPieceLine(session: session, under: over ? .row : .notes, links: over ? nil : links, besidePopover: popover, labelling: labelling)
                }
            }
    }
}

/// What stands on the map's line, lifted over the pencil's panel while that is open; `content` is told so.
struct PolkaOverPencil<Content: View>: View {
    @ObservedObject var panel: PencilPanel
    @ViewBuilder let content: (_ over: Bool) -> Content

    var body: some View {
        content(panel.shows).padding(.bottom, panel.shows ? PolkaSize.stripRest + panel.height + PolkaSpace.sm : 0)
    }
}
