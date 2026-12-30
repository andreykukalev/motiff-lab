import SwiftUI

/// The dialog over the whole piece screen: «Что делает касание», the question of the drawings, or the
/// name of an own phrase or part, or of any other place, asked («Назвать»).
enum PolkaPieceDialog {
    case touches
    case name(PhrasePlace)
    case place(PolkaPlaceNaming)
    /// A conversation with the assistant named («Переименовать», B-132).
    case conversation(AssistantChat)
    /// Whether every drawing on the pages of the notes goes.
    case erase(ClosedRange<Int>)

    /// What it asks for is kept in the piece.
    var changesPiece: Bool {
        switch self {
        case .name, .place, .erase: true
        case .touches, .conversation: false
        }
    }
}

/// The dialog open over the piece screen (PolkaPieceScreen), its notes or its PDF: the screen owns which, this chooses its
/// view and hands what it saves to the session's part that owns it.
struct PolkaPieceDialogView: View {
    let dialog: PolkaPieceDialog
    let session: PolkaPieceSession
    let close: () -> Void

    var body: some View {
        let text = session.text
        switch dialog {
        case .touches:
            PolkaTouchGuide(text: text, close: close)
        case .name(let place):
            PolkaNameDialog(title: text.format(place.part == nil ? "polkaPiece.name.phrase" : "polkaPiece.name.part", place.number),
                            placeholder: text["polkaPiece.name.field"], action: text["polkaPiece.name"], text: text,
                            line: text["polkaPiece.name.line"], initial: place.name, mayBeEmpty: true,
                            save: { session.phrases.name(place, $0) }, close: close)
        case .place(let asked):
            PolkaNameDialog(title: text["polkaPiece.name.place"], placeholder: text["polkaPiece.name.field"], action: text["polkaPiece.name"],
                            text: text, line: text[asked.bookmark == nil ? "polkaPiece.name.place.line" : "polkaPiece.name.line"],
                            initial: asked.name, mayBeEmpty: true, save: { session.phrases.bookmarks.name(asked, $0) }, close: close)
        case .erase(let pages):
            PolkaPenErase.Question(sheet: .notes, pages: pages, text: text, erase: { PolkaPencil(session).erase(pages) }, close: close)
        case .conversation(let chat):
            PolkaNameDialog(title: text["polkaPiece.assistant.chats.rename.title"], placeholder: text["polkaPiece.name.field"],
                            action: text["polkaPiece.assistant.chats.rename"], text: text,
                            line: text["polkaPiece.assistant.chats.rename.line"], initial: chat.name ?? "", mayBeEmpty: true,
                            save: { session.tools.assistant.conversations.rename(chat.id, $0) }, close: close)
        }
    }
}
