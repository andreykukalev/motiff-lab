import SwiftUI

/// The sheet of notes for VoiceOver and Switch Control: «Ноты», its value the pages in view (`pages`; said here and in the
/// open strip, Andrei's answer 6 of 21.12), whose actions do what the gestures do. «Показать панели» is the first of
/// them while the panels are away, «Спрятать панели» the last while they are not (brief 4.2.16). Away with the shelf, its
/// way back is an action here, as its corners are on the paper (PolkaWayBackCorners).
struct PolkaSheetElement: View {
    let session: PolkaPieceSession
    let pages: String
    @ObservedObject var panels: PolkaPanelsAway
    @ObservedObject var wayBack: PolkaWayBack

    /// What an action of the sheet does.
    enum Action {
        case showPanels, goBack, nextPage, previousPage, chooseBar, hidePanels

        /// Its name's key in the words.
        var name: String {
            switch self {
            case .showPanels: "polkaPiece.panels.show"
            case .goBack: "polkaPiece.wayBack.corner"
            case .nextPage: "pageView.next"
            case .previousPage: "pageView.previous"
            case .chooseBar: "polkaPiece.notes.chooseBar"
            case .hidePanels: "polkaPiece.panels.hide"
            }
        }
    }

    /// The sheet's actions in their order, by whether the panels are away and the place left has its corners on the paper (`back`).
    nonisolated static func actions(away: Bool, back: Bool) -> [Action] {
        let always: [Action] = [.nextPage, .previousPage, .chooseBar]
        return away ? (back ? [.showPanels, .goBack] : [.showPanels]) + always : always + [.hidePanels]
    }

    var body: some View {
        let text = session.text
        Color.clear
            .contentShape(Rectangle())
            .allowsHitTesting(false)
            .accessibilityElement()
            .accessibilityLabel(text["polkaPiece.notes"])
            .accessibilityValue(pages)
            .accessibilityHint(text["polkaPiece.notes.hint"])
            .accessibilityIdentifier("ml-notes")
            .accessibilityActions {
                ForEach(Self.actions(away: panels.away, back: wayBack.leads?.place != nil), id: \.self) { action in
                    Button(text[action.name]) { act(action) }
                }
            }
    }

    private func act(_ action: Action) {
        switch action {
        case .showPanels: panels.bringBack()
        case .goBack: wayBack.go()
        case .nextPage: session.turn(1)
        case .previousPage: session.turn(-1)
        case .chooseBar: session.chooseSoundBar()
        case .hidePanels: panels.hide()
        }
    }
}
