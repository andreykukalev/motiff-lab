import SwiftUI

/// What the card «Имя или заметка» of «Инструменты» holds (canvas B-06, B-68; Andrei, 31 December: it unfolds in the panel): the chosen place named, as in the place's
/// panel, or a note in words begun over it, the way to one without the stylus.
struct PolkaNamingContents: View {
    let session: PolkaPieceSession
    @ObservedObject private var selection: SelectionModel
    /// Observed for the place's name.
    @ObservedObject private var marks: MarksModel
    let name: (PolkaPieceDialog) -> Void

    init(session: PolkaPieceSession, name: @escaping (PolkaPieceDialog) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        marks = session.score.marksModel
        self.name = name
    }

    private var text: UIText { session.text }

    /// Why no note is begun on the notes shown.
    private var refused: String? { session.score.penRefusal.map { text[$0] } }

    var body: some View {
        let chosen = selection.selection
        let named = chosen.map { !session.phrases.nameGiven(to: $0).isEmpty } ?? false
        VStack(alignment: .leading, spacing: 0) {
            PolkaToolAction(title: text[named ? "polkaPiece.name.change" : "polkaPiece.name"], icon: .pencil) {
                session.offers.line.inPlace { if let chosen = selection.selection { name(session.phrases.bookmarks.asking(chosen)) } }
            }
            .accessibilityIdentifier("ml-naming-name")
            PolkaToolAction(title: text["polkaPiece.note"], icon: .note) {
                session.offers.line.inPlace {
                    if let chosen = selection.selection, session.piece.triesChange() { session.score.startNote(over: chosen.onset..<chosen.end) }
                }
            }
            .polkaUnavailable(refused)
            .accessibilityIdentifier("ml-naming-note")
            if let refused {
                Text(refused).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PolkaToolMeasure.lead)
                    .padding(.bottom, PolkaSpace.md)
                    .accessibilityHidden(true)
            }
        }
    }
}
