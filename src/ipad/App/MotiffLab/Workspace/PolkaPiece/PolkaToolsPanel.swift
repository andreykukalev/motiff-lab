import SwiftUI

/// «Инструменты» (canvas B-06; brief 7.1 rule 18), opened by its icon on the shelf's right: the tools for the chosen
/// place, one row each, and only those that are built (no row for a later stage's tool). In this stage's first step it
/// is the metronome's row alone, which needs no place (brief 4.4.8), so the panel is the same with and without one;
/// with a place its row under the header names it. A row opens its tool's panel in this one's place.
struct PolkaToolsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    let metronomePanel: () -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, metronomePanel: @escaping () -> Void) {
        self.session = session
        selection = session.score.selectionModel
        self.layout = layout
        self.close = close
        self.resize = resize
        self.metronomePanel = metronomePanel
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools, place: place, text: text,
                            close: close, resize: resize) {
            PolkaCard {
                PolkaMoreItem(title: text["polkaPiece.metronome"], sign: .icon(.metro), close: {}, action: metronomePanel)
            }
            .accessibilityIdentifier("ml-tools-panel")
        }
    }

    /// The chosen place as the shelf's block names it: its bars' count and its bars.
    private var place: PolkaPanelPlace? {
        selection.selection.map { chosen in
            PolkaPanelPlace(name: text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1), handwritten: false,
                            bars: barsText(chosen.firstBar, chosen.lastBar, text, short: true))
        }
    }
}
