import SwiftUI

/// Two of the musician's phrases or parts side by side on the piece screen (canvas F-07; brief 4.3.18), in the shared
/// view (PolkaPlacesCompare) over the notes' place: the notes' own view stays under it where it was, the strip and the
/// shelf stay, and the top bar gives the one way back, «К нотам» (`PolkaPieceCompare.header`). Play of a place makes
/// it the screen's place and plays it (`PolkaPiecePhrases.listen`), so the shelf names what sounds.
struct PolkaPieceCompare: View {
    @ObservedObject var session: PolkaPieceSession
    @ObservedObject var selection: SelectionModel
    /// The two, in the piece's order.
    let places: [PhrasePlace]
    let dark: Bool

    init(session: PolkaPieceSession, places: [PhrasePlace], dark: Bool) {
        self.session = session
        selection = session.score.selectionModel
        self.places = places
        self.dark = dark
    }

    var body: some View {
        let text = session.text
        let beats = session.player.barBeats
        if let piece = session.score.piece {
            let semitones = session.score.keyModel.shown
            PolkaPlacesCompare(places: places.map { Self.shown($0, beats: beats, text: text, piece: piece.id, semitones: semitones) }, pickupBeat: beats.pickupBeat,
                               chosen: places.firstIndex { $0 == session.phrases.place }, playing: session.playing,
                               unavailable: session.soundWaits, dark: dark, text: text,
                               panels: session.tools.panels, paper: session.tools.paperTouched,
                               listen: { session.phrases.listen(places[$0]) })
        }
    }

    /// A phrase or part as the shared view shows it: its number by hand, what it is, its ticks and bars, and its Play's name.
    /// `piece` is the piece its notes are engraved from, `semitones` the key the screen shows it in.
    static func shown(_ place: PhrasePlace, beats: BarBeats, text: UIText, piece: Int32? = nil, semitones: Int = 0) -> PolkaComparedPlace {
        PolkaComparedPlace(piece: piece, number: place.number, title: place.title(text), ticks: place.ticks, address: place.address(in: beats),
                           listen: text.format(place.part == nil ? "polkaPiece.compare.listen.phrase" : "polkaPiece.compare.listen.part", place.number),
                           semitones: semitones)
    }

    /// «Фразы 2 и 5 рядом», or «Места 2 и 3б рядом» where one is a part: the top bar's plate.
    static func title(_ places: [PhrasePlace], text: UIText) -> String {
        text.format(places.contains { $0.part != nil } ? "polkaPiece.compare.title.places" : "polkaPiece.compare.title.phrases",
                    places.map(\.number))
    }

    /// The top bar while two places stand side by side: «К нотам», the plate and the piece's title, nothing else.
    static func header(_ places: [PhrasePlace], piece: String, text: UIText, back: @escaping () -> Void) -> some View {
        PolkaPieceTopBar(title: piece, plate: title(places, text: text),
                         back: PolkaAction(title: text["polkaPiece.compare.back"], perform: back)) { EmptyView() }
    }
}
