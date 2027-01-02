import SwiftUI

/// The top bar over the whole piece: the plate, the piece's title, «Как устроена», which opens its panel and closes it, and the ×. While the app's version
/// of the sections is open only the × is there (canvas VP-10); it stays as it is while the musician marks their sections (VP-05).
struct PolkaWholeHeader: View {
    let title: String
    let text: UIText
    @Binding var panel: PolkaPieceScreen.Panel?
    let close: () -> Void

    var body: some View {
        PolkaPieceTopBar(title: title, plate: text["polkaPiece.whole"], way: .close(PolkaAction(title: text["polkaLibrary.close"], perform: close))) {
            if panel != .sectionGuess {
                let open = panel == .structure || panel == .playNow
                Button(text["polkaPiece.structure"]) {
                    PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                    panel = open ? nil : .structure
                }
                .buttonStyle(.polka(.normal, place: .panel))
                .polkaSelected(open)
                .accessibilityIdentifier("ml-structure")
            }
        }
    }
}

/// What of the whole piece follows it and the screen's open panel: «Сыграть сразу» and «Как устроена» (PolkaPlayNow, PolkaStructure), whose panels are closed with it.
struct PolkaWholeFollows: ViewModifier {
    let session: PolkaPieceSession
    /// The whole piece shows.
    let whole: Bool
    @Binding var open: PolkaOpenPanel

    func body(content: Content) -> some View {
        content
            .onChange(of: whole) { _, whole in
                session.offers.structure.whole(shows: whole)
                if !whole, open.kept?.isOfWhole == true { open.shown = nil }
            }
            .onChange(of: open.kept) { _, kept in
                session.offers.structure.panel(kept)
                session.offers.playNow.show(kept?.playNow)
                session.offers.harmony.show(kept?.isHarmony == true)
            }
    }
}
