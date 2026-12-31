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

    /// «Вся пьеса» in «Ещё»: the whole piece shows, and the pencil's lens goes. Changes `shown`.
    func showWhole(in session: PolkaPieceSession) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        PolkaPencil(session).take(nil)
        guard shown != .whole else { return }
        // The whole piece takes the notes' whole room.
        session.tools.window.leave()
        let notes = shown == nil ? PolkaNotesStand(session.score) : nil
        let crossing = PolkaViewCrossing.shared.begin(in: session.score.webView.window) { await notes?.chosen() }
        picture.sheet = nil
        shown = .whole
        PolkaViewCrossing.shared.arrive(crossing) { [picture] in await picture.frame(of: $0) }
    }

    /// What stands over the notes gives way to them, or to `next`; what plays stops with the whole piece (brief 4.7.13). With a `bar`
    /// touched in it, that becomes the place, and the notes come back at it. Changes `shown` and the transport, and with a `bar`
    /// the place and what the notes show.
    func leave(for next: Shown? = nil, at bar: Range<Double>? = nil, in session: PolkaPieceSession) {
        guard shown == .whole else {
            shown = next
            return
        }
        session.stopSound()
        let score = session.score
        let seen = (bar ?? score.selectionModel.selection.map { $0.onset..<$0.end }).flatMap(picture.seen)
        let crossing = PolkaViewCrossing.shared.begin(in: score.webView.window) { seen }
        shown = next
        // Two places side by side stand over the notes.
        guard next == nil else { return PolkaViewCrossing.shared.arrive(crossing) }
        Task {
            if let bar {
                await PolkaCarriedScore(score: score).still {
                    await score.select(bar.lowerBound, bar.upperBound, replaces: true)
                    await score.reveal(bar.lowerBound)
                }
            }
            PolkaViewCrossing.shared.arrive(crossing) { await PolkaNotesStand.frame(of: $0, in: score) }
        }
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
