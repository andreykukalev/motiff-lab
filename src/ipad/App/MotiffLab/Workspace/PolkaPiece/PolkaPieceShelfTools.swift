import SwiftUI

/// The side of the notes' shelf (brief 6.8.4 item 13 and 7.1 rule 18; kit rules, «Полка „Место в центре“»; canvas NE-06,
/// IN-05, B-06, B-24): «Падающие ноты», «Инструменты» and «Спросить», quiet icons selected while what they open is open; this shelf is only of
/// a piece with notes (B-118). They stay while the place's notes are hidden (Andrei, 30.12, over B-09 and O-04): the way out is in «Инструменты».
struct PolkaPieceShelfTools: View {
    let text: UIText
    /// The screen's open panel.
    @Binding var panel: PolkaOpenPanel
    /// Whether the falling notes are open, and what a press of their button does with them.
    let fallingOpen: Bool
    /// Why «Спросить» cannot be pressed; nil where it can.
    var asksNothing: PolkaAction?
    let falling: () -> Void

    var body: some View {
        quietButton(.fall, text["polkaPiece.falling"], selected: fallingOpen, press: falling).accessibilityIdentifier("ml-falling")
        quietButton(.tools, text["polkaPiece.tools"], opens: .tools).accessibilityIdentifier("ml-tools")
        quietButton(.ask, text["polkaPiece.ask"], opens: .assistant, unavailable: asksNothing?.title).accessibilityIdentifier("ml-ask")
            .polkaTells(asksNothing)
    }

    /// «Инструменты», «Спросить»: pressed again, the panel closes, and once more it is back (`PolkaOpenPanel.press`).
    private func quietButton(_ icon: PolkaIconName, _ title: String, opens wanted: PolkaPieceScreen.Panel, unavailable: String? = nil) -> some View {
        quietButton(icon, title, selected: panel.shows(wanted), unavailable: unavailable) { panel.press(wanted) }
    }

    /// One of the three: quiet (`text-muted`, the kit's 24) until what it opens is open, then selected as any shelf icon.
    private func quietButton(_ icon: PolkaIconName, _ title: String, selected open: Bool, unavailable: String? = nil, press: @escaping () -> Void) -> some View {
        PolkaShelfIconButton(icon: icon, title: title, selected: open, unavailable: unavailable,
                                    size: CGSize(width: PolkaShelfMeasure.edgeWidth, height: PolkaSize.reach),
                                    iconSize: PolkaMeasure.iconShelfQuiet, quiet: true) {
            if !open { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
            press()
        }
    }
}

extension PolkaPieceSession {
    /// VoiceOver's step on the lanes, `by` bars: as a tap there, inside a place that repeats, else anywhere in the piece.
    func moveSoundInWindow(by bars: Int) {
        moveSound(by: bars, inPlace: tools.window.repeated != nil)
    }

    /// «Падающие ноты» on the shelf: the window over the notes, with a place or without one, in the view it was left in; open
    /// already, it closes. What stands over the notes gives way to it.
    func pressFalling() {
        if tools.window.open { tools.window.close() } else { openFalling(tools.window.view) }
    }

    /// The window in `view`, open already or not, with what stands over the notes gone.
    func openFalling(_ view: PolkaFallingWindow.View) {
        tools.acts.beside?.leave(in: self)
        tools.window.show(view)
    }
}
