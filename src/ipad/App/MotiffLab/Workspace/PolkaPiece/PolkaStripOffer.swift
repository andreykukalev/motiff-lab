import Foundation

/// The one action the open strip offers (Andrei's answer 6 of 23.12; canvas PS-07; kit rules, «Знак
/// своей фразы» and «Части фразы»), by why it is open. The rule alone, pure (PolkaStripOfferTests); while a label is
/// walked the strip offers the walk's ways on instead (PolkaPieceStrip).
enum PolkaStripOffer: Equatable {
    /// After «С начала» in the shelf's middle (PolkaPieceAsLeft): «Вернуть прежнее».
    case bringBack
    /// «Повтор» touched with no place: «Выбрать фразу N» or «Выбрать строку N–M».
    case place(PolkaPlaceAtCursor.Place)
    /// What the musician's phrases offer.
    case phrase(PolkaPhraseCue)

    /// The offer for the `strip` as it is open:
    /// - for «Место не выбрано», what `noPlace` found to choose, or nothing;
    /// - after «С начала» (`bringsBack`), the way back;
    /// - else what the phrases offer (`cue`).
    static func of(strip: PolkaStripOpening?, noPlace: PolkaPlaceAtCursor.Found?, bringsBack: Bool,
                   cue: PolkaPhraseCue?) -> PolkaStripOffer? {
        if strip == .held(.noPlace) {
            if case .place(let place)? = noPlace { return .place(place) }
            return nil
        }
        if bringsBack { return .bringBack }
        return cue.map(PolkaStripOffer.phrase)
    }

    /// What VoiceOver is told once as the app opens the `strip` for «Место не выбрано», once `noPlace` is read: its `line` and
    /// the `action` it offers; nil at any other time.
    static func told(strip: PolkaStripOpening?, noPlace: PolkaPlaceAtCursor.Found?, line: String, action: String?) -> String? {
        guard strip == .held(.noPlace), let noPlace, noPlace != .reading else { return nil }
        return [line, action].compactMap { $0 }.joined(separator: ". ")
    }
}

/// What the piece's strip offers beside its phrases, each the one owner of its state: the piece opened as it was left
/// (PolkaPieceAsLeft), «Место не выбрано» (PolkaNoPlaceOffer) and the one observation at a piece's first opening, on the
/// thin strip's line (PolkaPieceObservation). Made with the session, which holds none of their state.
@MainActor
final class PolkaStripOffers {
    let asLeft: PolkaPieceAsLeft
    let noPlace: PolkaNoPlaceOffer
    let observation: PolkaPieceObservation

    init(piece: OpenPiece, score: ScoreController, player: Player, strip: PolkaStripModel, atCursor: PolkaPlaceAtCursor,
         text: UIText) {
        asLeft = PolkaPieceAsLeft(point: PolkaPieceResume(piece: piece.id, project: piece.own?.id, score: score, player: player),
                                  score: score, player: player, text: text)
        noPlace = PolkaNoPlaceOffer(score: score, player: player, strip: strip, atCursor: atCursor, text: text)
        observation = PolkaPieceObservation(piece: piece, score: score, text: text)
    }

    /// What follows the player, the strip and the pages. Once, from the session's `wire`; `host` is the session, `repeats` its tools.
    func wire(host: PolkaAsLeftHost, repeats: PolkaOwnRepeat) {
        asLeft.host = host
        asLeft.repeats = repeats
        noPlace.tell = { [weak host] in host?.show($0) }
        asLeft.wire()
        noPlace.wire()
    }
}
