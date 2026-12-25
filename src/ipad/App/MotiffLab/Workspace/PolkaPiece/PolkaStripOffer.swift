import Foundation

/// The one action the open strip offers (Andrei's answers 5 and 6 of 23.12; canvas F-08, F-13, PS-07; kit rules, «Знак
/// своей фразы» and «Части фразы»), by why it is open. The rule alone, pure (PolkaStripOfferTests); while a label is
/// walked the strip offers the walk's ways on instead (PolkaPieceStrip).
enum PolkaStripOffer: Equatable {
    /// The piece stands as it was opened: «С начала пьесы».
    case fromStart
    /// After it: «Вернуть прежнее».
    case bringBack
    /// «Повтор» touched with no place: «Выбрать фразу N» or «Выбрать строку N–M».
    case place(PolkaPlaceAtCursor.Place)
    /// What the musician's phrases offer.
    case phrase(PolkaPhraseCue)

    /// The offer for the `strip` as it is open:
    /// - for «Место не выбрано», what `noPlace` found to choose, or nothing;
    /// - after «С начала пьесы» (`bringsBack`), the way back;
    /// - as the piece opened, «С начала пьесы» while that would change anything (`awayFromStart`); but once the notes went
    ///   elsewhere by a touch of the strip (`jumped`), the phrase they went to, if there is one to choose;
    /// - else what the phrases offer (`cue`).
    static func of(strip: PolkaStripOpening?, noPlace: PolkaPlaceAtCursor.Found?, bringsBack: Bool, awayFromStart: Bool,
                   jumped: Bool, cue: PolkaPhraseCue?) -> PolkaStripOffer? {
        if strip == .held(.noPlace) {
            if case .place(let place)? = noPlace { return .place(place) }
            return nil
        }
        if bringsBack { return .bringBack }
        if strip == .held(.opening), awayFromStart, !jumped || cue == nil { return .fromStart }
        return cue.map(PolkaStripOffer.phrase)
    }

    /// What VoiceOver is told once as the app opens the `strip`: its `line` and the `action` it offers, for a piece that
    /// stands as it was left, and for «Место не выбрано» once `noPlace` is read; nil at any other time.
    static func told(strip: PolkaStripOpening?, standsAsLeft: Bool, noPlace: PolkaPlaceAtCursor.Found?, line: String, action: String?) -> String? {
        switch strip {
        case .held(.opening)? where standsAsLeft: break
        case .held(.noPlace)? where noPlace != nil && noPlace != .reading: break
        default: return nil
        }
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
        asLeft = PolkaPieceAsLeft(point: PolkaPieceResume(piece: piece.id, score: score, player: player), score: score, player: player,
                                  strip: strip, text: text)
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
