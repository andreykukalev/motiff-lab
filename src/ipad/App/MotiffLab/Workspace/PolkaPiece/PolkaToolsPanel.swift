import SwiftUI

/// «Инструменты» (canvas B-06; brief 7.1 rule 18), opened by its icon on the shelf's right: the tools for the chosen
/// place, one row each, and only those that are built (no row for a later stage's tool): «Полосы на клавиатуре», which
/// opens «Крупно» with the place's lanes (B-08) and so waits for a place; «Ритм», which opens its panel in this one's
/// place (B-41); and the metronome's row, which needs no place (brief 4.4.8). With a place its row under the header
/// names it.
struct PolkaToolsPanel: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    let layout: PolkaPiecePanelLayout
    let close: () -> Void
    let resize: (PolkaPanelHeight) -> Void
    /// Opens another panel in this one's place.
    let open: (PolkaPieceScreen.Panel) -> Void

    init(session: PolkaPieceSession, layout: PolkaPiecePanelLayout, close: @escaping () -> Void,
         resize: @escaping (PolkaPanelHeight) -> Void, open: @escaping (PolkaPieceScreen.Panel) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        self.layout = layout
        self.close = close
        self.resize = resize
        self.open = open
    }

    private var text: UIText { session.text }

    var body: some View {
        PolkaPiecePanelHost(layout: layout, title: text["polkaPiece.tools"], icon: .tools,
                            place: PolkaPanelPlace(chosen: selection.selection, text: text), text: text,
                            close: close, resize: resize) {
            PolkaCard {
                VStack(spacing: 0) {
                    PolkaMoreItem(title: text["polkaPiece.lanes"], sign: .icon(.keys), close: close) { session.rhythm.enterLanes(.keyboard) }
                        .polkaUnavailable(selection.selection == nil ? text["polkaPiece.choosePlaceFirst"] : nil)
                    PolkaRule(colour: PolkaColor.hair)
                    PolkaMoreItem(title: text["polkaPiece.rhythm"], sign: .icon(.rhythm), close: {}) { open(.rhythm) }
                    PolkaRule(colour: PolkaColor.hair)
                    PolkaMoreItem(title: text["polkaPiece.metronome"], sign: .icon(.metro), close: {}) { open(.metronome) }
                }
            }
            .accessibilityIdentifier("ml-tools-panel")
        }
    }
}

extension PolkaPanelPlace {
    /// The chosen place as the shelf's block names it, for a panel's row under its header: its bars' count and its
    /// bars; nil with no place.
    init?(chosen: ScoreSelection?, text: UIText) {
        guard let chosen else { return nil }
        self.init(name: text.count("polkaPiece.barCount", chosen.lastBar - chosen.firstBar + 1), handwritten: false,
                  bars: barsText(chosen.firstBar, chosen.lastBar, text, short: true))
    }
}
