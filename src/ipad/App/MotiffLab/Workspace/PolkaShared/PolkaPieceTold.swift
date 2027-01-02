import SwiftUI

/// A session's notice as a piece screen shows it (kit rules, «Сообщение»), the notes' or the recording's: the words,
/// and the way back when the notice has one, by the name it gives («Убрать 9.») or «Вернуть», else what the screen
/// offers with it (`offer`), or a removed material back.
struct PolkaPieceTold: View {
    let notice: PolkaSessionNotice
    let text: UIText
    let bringBack: () -> Void
    var offer: PolkaAction?
    @Environment(\.polkaMaterialsKeeper) private var keeper

    var body: some View {
        PolkaNotice(text: notice.words, spoken: notice.spoken, action: action, actionSpoken: notice.bringsBack ? notice.backSpoken : nil)
            .id(notice.id)
    }

    private var action: PolkaAction? {
        if notice.bringsBack { return PolkaAction(title: notice.backTitle ?? text["polkaPiece.bringBack"], perform: bringBack) }
        guard notice.offer == .bringMaterialBack else { return offer }
        return keeper.map { PolkaAction(title: PolkaSessionNotice.Offer.bringMaterialBack.title(text), perform: $0.bringBack) }
    }
}
