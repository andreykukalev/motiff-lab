import Foundation

/// «Сведения о пьесе» from «Ещё» of the piece screen (Andrei, 2026-12-16), as the library's root gives them to the
/// screen: the dialog is the library's, shown by the root over the screen (`open`). The title is the one of the
/// piece's line in the library, read as the screen is drawn, so the top bar shows what the details last wrote and the
/// notes are engraved again under a new title, and so its composer, under the title (the key, metre and tempo are the dialog's,
/// Andrei's answer 7 of 21.12); `told` is what the library tells over the shelf (a piece
/// that would not be deleted), each telling its own.
struct PolkaPieceDetails {
    let title: String
    var composer: String?
    var told: PolkaSessionNotice?
    let open: () -> Void
}
