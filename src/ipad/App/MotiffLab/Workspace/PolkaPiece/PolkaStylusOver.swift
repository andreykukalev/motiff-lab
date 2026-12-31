import SwiftUI

/// What stands over a sheet for the stylus, the notes or a PDF's pages: its buttons on the margin, its words and the palette at its tip.
struct PolkaStylusOver<Pen: PenHolder, Stylus: SheetStylus>: View {
    let text: UIText
    let stylus: Stylus
    let pen: Pen
    let panels: PolkaPanelsAway

    var body: some View {
        ZStack {
            PolkaStylusMargin(text: text, stylus: stylus, margin: stylus.margin, pen: pen, panels: panels)
            PolkaStylusWords(text: text, pen: pen, hint: stylus.hint, margin: stylus.margin)
            PolkaStylusPalette(text: text, palette: stylus.palette, pen: pen, margin: stylus.margin, hand: stylus.hand)
        }
    }
}

/// What the stylus tells, on the notes and on a PDF's pages alike.
enum PolkaStylusTells {
    /// What was written could not be kept.
    static func lost(_ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaRecording.saved.told.failed"], detail: text["polkaRecording.saved.told.failed.more"])
    }

    /// A step taken back or done again, for VoiceOver.
    @MainActor static func say(_ kind: InkStep.Kind, _ move: InkHistory.Move, _ text: UIText) {
        UIAccessibility.post(notification: .announcement, argument: text["polkaPiece.stylus.told.\(move.rawValue).\(kind.rawValue)"])
    }
}

extension PolkaPencil {
    /// What the stylus tells on the notes: a stroke that could not be kept, and a step taken back or done again. The pencil turned on by
    /// its palette shows in the top bar, whose × puts it away.
    func wire() {
        score.stylus.palette.turnsOn = { [weak session] in
            session?.tools.panels.bringBack()
            session?.phrases.closePencilHint()
        }
        score.stylus.lost = { [weak session] in
            guard let session, session.piece.triesChange() else { return }
            session.show(PolkaStylusTells.lost(session.text))
        }
        score.stylus.said = { [text = session.text] kind, move in PolkaStylusTells.say(kind, move, text) }
        score.stylus.steppedOn = { [told = session.told] in told.close(offering: .putDrawingsBack) }
    }
}
