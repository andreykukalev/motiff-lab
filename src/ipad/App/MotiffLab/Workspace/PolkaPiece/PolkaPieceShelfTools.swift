import SwiftUI

/// The side of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Полка „Место в центре“»; canvas PS-01,
/// B-06, B-24): «Инструменты» and «Спросить», quiet icons selected while their panels are open; this shelf is only of
/// a piece with notes (B-118). While the place's notes are hidden the one way out, «Показать ноты», stands in their
/// place and is as wide as the two (B-09, O-04), so nothing moves.
struct PolkaPieceShelfTools: View {
    @ObservedObject var hiding: PolkaHiddenNotes
    let text: UIText
    /// The screen's open panel.
    @Binding var panel: PolkaPieceScreen.Panel?

    var body: some View {
        if hiding.hidden {
            showButton
        } else {
            quietButton(.tools, text["polkaPiece.tools"], opens: .tools).accessibilityIdentifier("ml-tools")
            quietButton(.ask, text["polkaPiece.ask"], opens: .assistant).accessibilityIdentifier("ml-ask")
        }
    }

    /// «Показать ноты»; for an own phrase VoiceOver hears whose («Показать ноты фразы 3», O-04).
    private var showButton: some View {
        let own = hiding.ownName
        let spoken = own.map { text.format("polkaPiece.hidden.show.phrase", $0) } ?? text["polkaPiece.hidden.show"]
        return Button(text["polkaPiece.hidden.show"], action: hiding.show)
            .buttonStyle(PolkaBrassButtonStyle(width: 2 * PolkaMeasure.shelfEdgeWidth))
            .accessibilityLabel(spoken)
            .accessibilityIdentifier("ml-hidden-show")
    }

    /// «Инструменты», «Спросить»: quiet (`text-muted`, the kit's 24) until its panel is open, then selected as any shelf
    /// icon; pressed again, the panel closes.
    private func quietButton(_ icon: PolkaIconName, _ title: String, opens wanted: PolkaPieceScreen.Panel) -> some View {
        let open = panel == wanted
        return PolkaShelfIconButton(icon: icon, title: title, selected: open,
                                    size: CGSize(width: PolkaMeasure.shelfEdgeWidth, height: PolkaSize.reach),
                                    iconSize: PolkaMeasure.iconShelfQuiet, quiet: true) {
            if open {
                panel = nil
            } else {
                PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame)
                panel = wanted
            }
        }
    }
}
