import SwiftUI

/// The piece screen's top bar as stage 1 fills it (canvas B-62, P-01): what is known of the piece beside its title, read
/// from music-core through the kept models (the composer from the project, the written key from KeyViewModel, the piece's
/// own tempo from the playback score, the meter from the library's card of the piece, read as it opens, `details`, so it
/// is not read a second way here; landscape gives all four, portrait the key and the meter), and «Ещё» at its end (B-102).
/// The title and composer are the ones of the piece's line in the library (`details`), so what «Сведения о пьесе»
/// writes while the piece is open shows at once. A piece with a recording beside its notes has the materials button
/// before «Ещё» (B-10; PolkaMaterialsButton).
struct PolkaPieceHeader: View {
    let session: PolkaPieceSession
    let landscape: Bool
    let details: PolkaPieceDetails?
    let materials: PolkaPieceMaterials
    /// Opens «Что делает касание» over the screen.
    let touches: () -> Void
    let back: () -> Void
    @ObservedObject private var key: KeyViewModel
    @ObservedObject private var tempo: TempoSetting

    init(session: PolkaPieceSession, landscape: Bool, details: PolkaPieceDetails? = nil, materials: PolkaPieceMaterials,
         touches: @escaping () -> Void, back: @escaping () -> Void) {
        self.session = session
        self.landscape = landscape
        self.details = details
        self.materials = materials
        self.touches = touches
        self.back = back
        key = session.score.keyModel
        tempo = session.player.tempo
    }

    var body: some View {
        let text = session.text
        PolkaPieceTopBar(title: details?.title ?? session.score.piece?.title ?? session.piece.title, subtitle: subtitle,
                         back: PolkaAction(title: text["polkaPiece.library"], perform: back)) {
            PolkaMaterialsButton(materials: materials)
            PolkaMoreButton(name: text["polkaPiece.more"]) { close in
                PolkaPieceMore(session: session, landscape: landscape, details: details?.open, touches: touches, close: close)
            }
        }
    }

    private var subtitle: String? {
        let pieceTempo = tempo.reading.flatMap { $0.known && $0.pieceSource != "default" ? $0.pieceText : nil }
        let composer = details.map { $0.composer } ?? session.piece.own?.composer
        let known = landscape ? [composer, key.originalName, details?.meter, pieceTempo] : [key.originalName, details?.meter]
        let words = known.compactMap { $0 }.filter { !$0.isEmpty }
        return words.isEmpty ? nil : words.joined(separator: " · ")
    }
}
