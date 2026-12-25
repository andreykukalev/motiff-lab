import SwiftUI

/// The PDF of a piece that has notes too, over its notes' screen (kit rules, «У пьесы есть и PDF, и ноты, открыт PDF
/// (PS-12)»): the pages as on a PDF's own screen (PolkaPdfFrame), «PDF | Ноты» in the top bar, and the notes' shelf with the
/// pages in its middle. The shelf and the open panel are the notes' screen's own, given by it. The notes stay alive under
/// it and sound on. Its pages are PolkaPdfBeside's.
struct PolkaPiecePdfScreen<Panel: View, Shelf: View>: View {
    let pages: PolkaPdfSession
    let materials: PolkaPieceMaterials
    let details: PolkaPieceDetails?
    let panelOpen: Bool
    /// The panel is kept behind the pages, and what puts it there (PolkaOpenPanel).
    let panelBehind: Bool
    let leavePanel: () -> Void
    /// «Настройки» and «Записи себя» of «Ещё».
    let settings: (() -> Void)?
    let takes: () -> Void
    let back: () -> Void
    @ViewBuilder let panel: (PolkaPiecePanelLayout) -> Panel
    @ViewBuilder let shelf: () -> Shelf

    var body: some View {
        PolkaPdfFrame(session: pages, panelOpen: panelOpen, panelBehind: panelBehind, leavePanel: leavePanel) { room in
            PolkaPdfHeader(session: pages, room: room, details: details, materials: materials,
                           counting: pages.notes?.tools.counting, settings: settings, takes: takes, back: back)
        } panel: { layout in
            panel(layout)
        } shelf: {
            shelf()
        }
        .onDisappear { pages.pdf.keepView() }
    }
}
