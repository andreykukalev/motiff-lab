import Foundation

/// What stands over the notes in their place: two of the musician's phrases or parts side by side (PolkaPieceCompare), two
/// places of a label (PolkaPieceLabelCompare), or the whole piece small (PolkaWholePiece): the screen's, and the one owner
/// of which.
@MainActor
final class PolkaPlacesBeside: ObservableObject {
    enum Shown: Equatable {
        /// In the piece's order.
        case phrases([PhrasePlace])
        case labelled(PolkaLabelPair)
        case whole
    }

    /// nil while the notes show.
    @Published var shown: Shown?
    /// The whole piece's picture, kept while its screen is open.
    let picture = PolkaWholePicture()

    init(_ shown: Shown? = nil) {
        self.shown = shown
    }

    /// «Вся пьеса» in the open strip: the whole piece shows, and the pencil's lens goes. Changes `shown`.
    func showWhole(in session: PolkaPieceSession) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        PolkaPencil(session).take(nil)
        shown = .whole
    }

    /// What stands over the notes gives way to them, or to `next`; what plays stops with the whole piece (brief 4.7.13).
    /// Changes `shown` and the transport.
    func leave(for next: Shown? = nil, in session: PolkaPieceSession) {
        if shown == .whole { session.stopSound() }
        shown = next
    }

    /// A place of the pair touched: in this piece it becomes the screen's place, as a place a label's walk comes to;
    /// a place of another piece opens that piece with the same two side by side. Changes `shown`.
    func choose(_ index: Int, of pair: PolkaLabelPair, _ links: PolkaLabelLinks, in session: PolkaPieceSession) {
        var chosen = pair
        chosen.chosen = index
        guard links.catalogue.file(of: pair.places[index].project) == session.piece.file else { return links.open(.pair(chosen)) }
        shown = .labelled(chosen)
        Task { await session.labels.arrive(at: chosen.walk) }
    }

    /// «Открыть в пьесе» of a place of the pair: the notes show again at it, here or in its own piece. Changes `shown`.
    func open(_ index: Int, of pair: PolkaLabelPair, _ links: PolkaLabelLinks, in session: PolkaPieceSession) {
        var chosen = pair
        chosen.chosen = index
        guard links.catalogue.file(of: pair.places[index].project) == session.piece.file else { return links.open(.walk(chosen.walk)) }
        shown = nil
        Task { await session.labels.arrive(at: chosen.walk) }
    }
}
