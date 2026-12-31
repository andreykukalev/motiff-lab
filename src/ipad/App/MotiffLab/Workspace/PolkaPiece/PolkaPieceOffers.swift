import Foundation

/// What the piece offers by itself, each the one owner of its state: the piece opened as it was left
/// (PolkaPieceAsLeft), what may be taken with no place (PolkaNoPlaceOffer), what the tools take by themselves there (PolkaToolsLine) and
/// the one observation at a piece's first opening, on the piece's line (PolkaPieceObservation). Made with the session, which holds none of their state.
@MainActor
final class PolkaPieceOffers {
    let asLeft: PolkaPieceAsLeft
    let noPlace: PolkaNoPlaceOffer
    let line: PolkaToolsLine
    let observation: PolkaPieceObservation
    /// «Сыграть сразу» of the whole piece.
    let playNow: PolkaPlayNow
    /// «Как устроена» of the whole piece.
    let structure: PolkaStructure

    init(piece: OpenPiece, score: ScoreController, player: Player, atCursor: PolkaPlaceAtCursor,
         text: UIText) {
        asLeft = PolkaPieceAsLeft(point: PolkaPieceResume(piece: piece.id, project: piece.own?.id, score: score, player: player), score: score, player: player, text: text)
        noPlace = PolkaNoPlaceOffer(score: score, player: player, atCursor: atCursor, text: text)
        line = PolkaToolsLine(score: score, player: player, atCursor: atCursor)
        observation = PolkaPieceObservation(piece: piece, score: score, text: text)
        playNow = PolkaPlayNow(piece: piece, score: score, player: player, line: line, language: text.language)
        structure = PolkaStructure(piece: piece, player: player)
    }

    /// What follows the player and the place. Once, from the session's `wire`; `host` is the session, `tools` its tools.
    func wire(host: PolkaAsLeftHost & PolkaPlayNowHost, tools: PolkaPieceTools) {
        asLeft.host = host
        asLeft.wire()
        noPlace.wire(panels: tools.panels, asLeft: asLeft)
        line.holds = { [weak tools] in tools?.workInPlace ?? false }
        line.wire(released: tools.workChanged)
        playNow.wire(host: host, chords: tools.chords, rhythm: tools.rhythm)
        structure.wire { [weak host] in host?.show(PolkaSessionNotice(text: $0)) }
    }

    /// «Повтор» touched with no place: where one is taken stands out, in the usual middle of the shelf, which the question where to
    /// begin gives way to.
    func pointAtPlace() {
        asLeft.answer()
        noPlace.ask()
    }
}
