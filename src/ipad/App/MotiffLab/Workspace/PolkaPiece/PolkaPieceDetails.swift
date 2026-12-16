import Foundation

/// «Сведения о пьесе» from «Ещё» of the piece screen (Andrei, 2026-12-16), as the library's root gives them to the
/// screen: the dialog is the library's, shown by the root over the screen (`open`). The title and composer are the
/// ones of the piece's line in the library, read as the screen is drawn, so the top bar shows what the details last
/// wrote and the notes are engraved again under a new title; `told` is what the library tells over the shelf (a piece
/// that would not be deleted), each telling its own.
struct PolkaPieceDetails {
    let title: String
    let composer: String?
    /// The piece's meter as its card in the library says it (`PolkaPieceCard`, music-core's `project.card`); nil until
    /// the card is read, and for a piece without notes.
    var meter: String?
    var told: PolkaPieceSession.Notice?
    let open: () -> Void
}
