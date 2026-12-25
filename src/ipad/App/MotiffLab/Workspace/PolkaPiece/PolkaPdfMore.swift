import SwiftUI

/// «Ещё» of a PDF (canvas PD-06): the notes' menu without what needs notes. «Эта пьеса»; «Как читать»: how many pages are on
/// the screen, kept for each shape of it, turned one view at a time or as one scroll, «Полстраницы вперёд», the page's size,
/// «Спрятать панели», the way to put them away without touching a page, and «Игра с листа»; «Настройки» under both. The choices are
/// PdfViewModel's, which every PDF shows by. What this build has not is not shown: «Оглавление».
struct PolkaPdfMore: View {
    let session: PolkaPdfSession
    let room: PolkaPdfRoom
    /// The piece's sources and takes; nil for a piece that is only a PDF.
    let materials: PolkaPieceMaterials?
    /// «Получить ноты»; nil where the piece has them, or they are being read.
    let getNotes: (() -> Void)?
    let details: (() -> Void)?
    let settings: (() -> Void)?
    let takes: (() -> Void)?
    let close: () -> Void
    @ObservedObject private var view = PdfViewModel.shared
    /// «Материалы» was touched: the piece's sources show in place of the groups.
    @State private var sources = false
    @Environment(\.dynamicTypeSize) private var typeSize

    init(session: PolkaPdfSession, room: PolkaPdfRoom, materials: PolkaPieceMaterials?, getNotes: (() -> Void)?, details: (() -> Void)?,
         settings: (() -> Void)?, takes: (() -> Void)?, close: @escaping () -> Void) {
        (self.session, self.room, self.materials) = (session, room, materials)
        (self.getNotes, self.details, self.settings, self.takes, self.close) = (getNotes, details, settings, takes, close)
    }

    private var text: UIText { session.text }

    var body: some View {
        if sources, let materials {
            PolkaMaterialsList(materials: materials, close: close).frame(width: PolkaSize.panelWidth)
        } else {
            PolkaMoreGroups {
                PolkaPieceMorePiece(text: text, materials: materials, getNotes: getNotes, takes: takes, details: details, sources: $sources, close: close)
            } reading: {
                reading
            } foot: {
                if let settings {
                    PolkaMoreRow(title: text["polkaLibrary.settings"], sign: .icon(.gear), close: close, action: settings)
                        .accessibilityIdentifier("ml-more-settings")
                }
            }
        }
    }

    @ViewBuilder private var reading: some View {
        PolkaMoreHeading(words: text["polkaPiece.more.reading"])
        Grid(alignment: .leading, horizontalSpacing: PolkaSpace.md, verticalSpacing: PolkaSpace.sm) {
            // One page at a time in a narrow window, and in a PDF that has no more: nothing to choose.
            if !room.narrow, session.pdf.pageCount > 1 {
                PolkaRule()
                PolkaMoreChoice(name: text["polkaPdf.more.pages"], under: typeSize.isAccessibilitySize) {
                    PolkaSegments(name: text["polkaPdf.more.pages"], options: [
                        PolkaOption(value: false, title: text["polkaPdf.more.one"]),
                        PolkaOption(value: true, title: text["polkaPdf.more.two"]),
                    ], selection: Binding(get: { view.settings.two(landscape: room.landscape) }, set: { view.choose(two: $0, landscape: room.landscape) }))
                }
            }
            PolkaRule()
            PolkaMoreChoice(name: text["polkaPiece.more.turning"], under: typeSize.isAccessibilitySize) {
                PolkaSegments(name: text["polkaPiece.more.turning"], options: [
                    PolkaOption(value: PageViewSettings.Turning.pages, title: text["polkaPiece.more.pages"]),
                    PolkaOption(value: PageViewSettings.Turning.scroll, title: text["polkaPiece.more.scroll"]),
                ], selection: Binding(get: { view.settings.turning }, set: { view.choose($0) }))
            }
            if view.settings.turning == .pages {
                PolkaRule()
                PolkaToggle(title: text["polkaPiece.more.ahead"], detail: text["polkaPdf.more.ahead.when"],
                            isOn: Binding(get: { view.settings.ahead }, set: { view.choose(ahead: $0) }))
                    .padding(.horizontal, PolkaSpace.sm)
            }
            PolkaRule()
            PolkaMoreChoice(name: text["polkaPiece.more.pageSize.name"], under: typeSize.isAccessibilitySize) {
                PolkaTempo(value: text.percent(view.settings.percent), caption: nil, name: text["polkaPiece.more.pageSize.name"],
                           slower: PolkaAction(title: text["polkaPdf.more.smaller"]) { view.resize(by: -1) },
                           faster: PolkaAction(title: text["polkaPdf.more.larger"]) { view.resize(by: 1) },
                           canSlow: view.settings.percent > PdfViewSettings.percents.lowerBound,
                           canSpeed: view.settings.percent < PdfViewSettings.percents.upperBound)
            }
        }
        if session.mayHidePanels {
            PolkaMoreRow(title: text["polkaPiece.panels.hide"], sign: .canvas(.hidePanels), close: close, action: session.panels.hide)
            PolkaMoreRow(title: text["polkaPiece.sightReading"], sign: .canvas(.sightReading), close: close, action: session.startSightReading)
        }
    }
}
