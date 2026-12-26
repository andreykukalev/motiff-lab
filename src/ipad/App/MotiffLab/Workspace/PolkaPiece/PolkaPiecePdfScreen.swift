import SwiftUI

/// The PDF of a piece that has notes too, over its notes' screen (kit rules, «У пьесы есть и PDF, и ноты, открыт PDF
/// (PS-12)»): the pages, the shelf and the metronome's panel of a PDF without notes, for each of the piece's views has its
/// own set and a PDF is never played (Andrei, 26.12, № 28), and «PDF | Ноты» in the top bar. The notes stay alive under it,
/// silent, with their open panel. Its pages are PolkaPdfBeside's.
struct PolkaPiecePdfScreen: View {
    let pages: PolkaPdfSession
    let materials: PolkaPieceMaterials
    let details: PolkaPieceDetails?
    /// «Настройки» and «Записи себя» of «Ещё».
    let settings: (() -> Void)?
    let takes: () -> Void
    let back: () -> Void
    @State private var metronome = false

    var body: some View {
        PolkaPdfFrame(session: pages, panelOpen: metronome, leavePanel: { metronome = false }) { room in
            PolkaPdfHeader(session: pages, room: room, details: details, materials: materials, settings: settings, takes: takes, back: back)
        } panel: { layout in
            PolkaPdfMetronomePanel(layout: layout, text: pages.text, metreKnown: true, close: { metronome = false })
        } shelf: {
            PolkaPdfShelf(session: pages, pdf: pages.pdf) {
                if !metronome { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
                metronome.toggle()
            }
        }
        .onDisappear { pages.pdf.keepView() }
    }
}
