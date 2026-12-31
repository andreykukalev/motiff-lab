import Foundation

/// What stands over the notes in their place: two places of the piece compared (PolkaPieceCompare), two
/// places of a label of different pieces (PolkaPieceLabelCompare), or the whole piece small (PolkaWholePiece): the screen's, and the one owner
/// of which.
@MainActor
final class PolkaPlacesBeside: ObservableObject {
    enum Shown: Equatable {
        /// Two places of this piece, in its order.
        case places([Range<Double>])
        /// Two of different pieces.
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

    /// Two places of a label on the screen of the piece in `file`: compared where both are this piece's.
    static func shown(_ pair: PolkaLabelPair, _ catalogue: LabelCatalogue, on file: URL?) -> Shown {
        guard file != nil, pair.places.allSatisfy({ catalogue.file(of: $0.project) == file }) else { return .labelled(pair) }
        return .places(pair.places.map(\.ticks).sorted { $0.lowerBound < $1.lowerBound })
    }

    /// Whether the piece's strip stays under what shows: not under the whole piece, which is its own map, nor under two pieces' places, which no map of one piece shows.
    var hasStrip: Bool {
        switch shown {
        case .labelled, .whole: false
        case .places, nil: true
        }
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

    /// «К 3.» under two places compared: the notes show again at `tick`, what is heard of the two having stopped. Changes `shown`, the transport and the cursor.
    func leave(to tick: Double, in session: PolkaPieceSession) {
        if session.player.hearingAlone { session.player.stopAlone() } else { session.stopSound() }
        shown = nil
        Task {
            // The cursor goes back to where it stood before the two were heard, and only then to the place asked for.
            _ = await settled { !session.playing && !session.player.hearingAlone }
            session.player.apply(.place(tick))
            await session.score.reveal(tick)
        }
    }

    /// Play of a place of the pair: the place it is plays or pauses; another becomes the screen's place and plays, in its own piece, which opens with the
    /// same two side by side. Changes `shown`, the place and the sound.
    func listen(_ index: Int, of pair: PolkaLabelPair, _ links: PolkaLabelLinks, in session: PolkaPieceSession) {
        var chosen = pair
        (chosen.chosen, chosen.plays) = (index, true)
        guard links.catalogue.file(of: pair.places[index].project) == session.piece.file else { return links.open(.pair(chosen)) }
        if pair.places[index].ticks == session.labels.placeTicks { return session.play() }
        shown = .labelled(chosen)
        Task { await session.labels.arrive(at: chosen.walk) }
    }

    /// The place `pair` was opened to hear plays, once the piece has its sound and it is the screen's place. Starts the sound, changes `shown`.
    func playArrived(_ pair: PolkaLabelPair, in session: PolkaPieceSession) async {
        guard pair.plays, session.soundWaits == nil else { return }
        guard await settled({ session.labels.placeTicks == pair.places[pair.chosen].ticks }), !Task.isCancelled else { return }
        var heard = pair
        heard.plays = false
        shown = .labelled(heard)
        if !session.playing { session.play() }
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
