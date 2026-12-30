import Foundation

/// What the piece offers by itself, each the one owner of its state: the piece opened as it was left
/// (PolkaPieceAsLeft), what may be taken with no place (PolkaNoPlaceOffer) and the one observation at a piece's first opening, on the
/// piece's line (PolkaPieceObservation). Made with the session, which holds none of their state.
@MainActor
final class PolkaPieceOffers {
    let asLeft: PolkaPieceAsLeft
    let noPlace: PolkaNoPlaceOffer
    let observation: PolkaPieceObservation

    init(piece: OpenPiece, score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor,
         text: UIText) {
        asLeft = PolkaPieceAsLeft(point: PolkaPieceResume(piece: piece.id, project: piece.own?.id, score: score, player: player), score: score, player: player, text: text)
        noPlace = PolkaNoPlaceOffer(score: score, player: player, atCursor: atCursor, text: text)
        observation = PolkaPieceObservation(piece: piece, score: score, text: text)
    }

    /// What follows the player and the place. Once, from the session's `wire`; `host` is the session, `repeats` its tools.
    func wire(host: PolkaAsLeftHost, repeats: PolkaOwnRepeat, panels: PolkaPanelsAway) {
        asLeft.host = host
        asLeft.repeats = repeats
        asLeft.wire()
        noPlace.wire(panels: panels, asLeft: asLeft)
    }

    /// «Повтор» touched with no place: where one is taken stands out, in the usual middle of the shelf, which the question where to
    /// begin gives way to.
    func pointAtPlace() {
        asLeft.answer()
        noPlace.ask()
    }
}
