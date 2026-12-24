import SwiftUI

/// The sheet of notes for VoiceOver and Switch Control: «Ноты», its value the pages in view (`pages`; said here and in the
/// open strip, Andrei's answer 6 of 21.12), whose actions do what the gestures do. «Показать панели» is the first of
/// them while the panels are away, «Спрятать панели» the last while they are not (brief 4.2.16), but in «Крупно», whose
/// bars stay (`PolkaPieceTools.hidePanels`).
struct PolkaSheetElement: View {
    let session: PolkaPieceSession
    let pages: String
    @ObservedObject var panels: PolkaPanelsAway
    @ObservedObject var rhythm: PolkaRhythmModel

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
                if panels.away { Button(text["polkaPiece.panels.show"], action: panels.bringBack) }
                Button(text["pageView.next"]) { session.turn(1) }
                Button(text["pageView.previous"]) { session.turn(-1) }
                Button(text["polkaPiece.notes.chooseBar"]) { session.chooseSoundBar() }
                if !panels.away, !rhythm.open { Button(text["polkaPiece.panels.hide"], action: session.tools.hidePanels) }
            }
    }
}
