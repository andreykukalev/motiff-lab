import SwiftUI

/// What «Имя или заметка» of «Инструменты» opens (canvas B-06, B-68; behavior.md, part 10): the chosen place named, as in the place's
/// panel, or a note in words begun over it, the way to one without the stylus.
struct PolkaNamingPanel: View {
    let session: PolkaPieceSession
    @ObservedObject private var selection: SelectionModel
    /// Observed for the place's name.
    @ObservedObject private var marks: MarksModel
    let name: (PolkaPieceDialog) -> Void
    let note: (Range<Double>) -> Void

    init(session: PolkaPieceSession, name: @escaping (PolkaPieceDialog) -> Void, note: @escaping (Range<Double>) -> Void) {
        self.session = session
        selection = session.score.selectionModel
        marks = session.score.marksModel
        self.name = name
        self.note = note
    }

    private var text: UIText { session.text }

    /// Why no note is begun on the notes shown.
    private var refused: String? { session.score.penRefusal.map { text[$0] } }

    var body: some View {
        let chosen = selection.selection, waits = PolkaNoPlaceLine.waits(chosen, text)
        let named = chosen.map { !session.phrases.nameGiven(to: $0).isEmpty } ?? false
        VStack(alignment: .leading, spacing: 0) {
            if chosen == nil { PolkaNoPlaceLine(session: session) }
            PolkaMoreItem(title: text[named ? "polkaPiece.name.change" : "polkaPiece.name"], sign: .icon(.pencil), close: {}, action: {
                if let chosen { name(session.phrases.bookmarks.asking(chosen)) }
            })
            .polkaUnavailable(waits)
            .accessibilityIdentifier("ml-naming-name")
            PolkaRule(colour: PolkaColor.hair)
            PolkaMoreItem(title: text["polkaPiece.note"], sign: .icon(.note), close: {}, action: {
                if let chosen { note(chosen.onset..<chosen.end) }
            })
            .polkaUnavailable(waits ?? refused)
            .accessibilityIdentifier("ml-naming-note")
            if let refused {
                Text(refused).polkaText(PolkaType.caption).foregroundStyle(PolkaColor.textMuted).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, PolkaSpace.sm)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, PolkaSpace.sm)
        .padding(.vertical, PolkaSpace.md)
        .onAppear { PolkaSpeed.untilDrawn(PolkaSpeed.panelFirstFrame) }
    }
}
