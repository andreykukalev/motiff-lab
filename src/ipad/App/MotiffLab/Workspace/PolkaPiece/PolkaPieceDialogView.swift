import SwiftUI

/// The dialog over the whole piece screen: «Что делает касание», «Свой темп» or «Темп пьесы» for the tempo as read, or the
/// name of an own phrase or part asked («Назвать»), or «Найти или написать свою метку» for the chosen place.
enum PolkaPieceDialog {
    case touches
    case tempo(PolkaTempoDialog.Asked, TempoReading)
    case name(PhrasePlace)
    /// A conversation with the assistant named («Переименовать», B-132).
    case conversation(AssistantChat)
    case label
}

/// The dialog open over the piece screen (PolkaPieceScreen), its notes or its PDF: the screen owns which, this chooses its
/// view and hands what it saves to the session's part that owns it.
struct PolkaPieceDialogView: View {
    let dialog: PolkaPieceDialog
    let session: PolkaPieceSession
    /// The library's labels; nil with no library behind the screen, where no label is written.
    let catalogue: LabelCatalogue?
    let close: () -> Void

    var body: some View {
        let text = session.text
        switch dialog {
        case .touches:
            PolkaTouchGuide(text: text, close: close)
        case .tempo(let asked, let reading):
            PolkaTempoDialog(asked: asked, reading: reading, session: session, close: close)
        case .name(let place):
            PolkaNameDialog(title: text.format(place.part == nil ? "polkaPiece.name.phrase" : "polkaPiece.name.part", place.number),
                            placeholder: text["polkaPiece.name.field"], action: text["polkaPiece.name"], text: text,
                            line: text["polkaPiece.name.line"], initial: place.name, mayBeEmpty: true,
                            save: { session.phrases.name(place, $0) }, close: close)
        case .conversation(let chat):
            PolkaNameDialog(title: text["polkaPiece.assistant.chats.rename.title"], placeholder: text["polkaPiece.name.field"],
                            action: text["polkaPiece.assistant.chats.rename"], text: text,
                            line: text["polkaPiece.assistant.chats.rename.line"], initial: chat.name ?? "", mayBeEmpty: true,
                            save: { session.tools.assistant.conversations.rename(chat.id, $0) }, close: close)
        case .label:
            if let catalogue { PolkaPieceLabelWriting(session: session, catalogue: catalogue, close: close) }
        }
    }
}
