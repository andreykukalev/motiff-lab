import Combine
import Foundation

/// What a piece opened as it was left asks of the piece screen's session (PolkaPieceSession is it): a notice shown over
/// the notes.
@MainActor
protocol PolkaAsLeftHost: AnyObject {
    /// A message on the piece's line, told to VoiceOver.
    func show(_ shown: PolkaSessionNotice)
}

/// A piece already played, opened as the musician left it (kit, «Открытие»; canvas NT-01): the place, the repeat, the speed, the
/// hand and the cursor back with no sound, and no question. The one owner of how far it is back; the resume point itself is `point`'s.
@MainActor
final class PolkaPieceAsLeft {
    /// How far the piece is back where it was left.
    private enum Return {
        /// Not yet: the sound and the pages are awaited.
        case coming
        case done
        /// The pages were not drawn in time, so nothing was brought back.
        case missed
    }

    /// Where the musician stopped, as the project keeps it.
    let point: PolkaPieceResume
    /// The cursor the piece was left at, while it stands so; nil once the place or the cursor is another.
    private(set) var left: Double?
    weak var host: PolkaAsLeftHost?
    /// The engine has told the cursor where the piece was left: from then another cursor is the musician's.
    private var arrived = false
    private var back = Return.coming
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private var following: AnyCancellable?

    init(point: PolkaPieceResume, score: ScoreController, player: Player, text: UIText) {
        self.point = point
        self.score = score
        self.player = player
        self.text = text
    }

    /// What follows the cursor. Once, from the session's `wire`.
    func wire() {
        following = player.$tick.removeDuplicates().sink { [weak self] tick in self?.cursorMoved(to: tick) }
    }

    /// Where the piece starts: its pickup, or its first bar.
    private var start: Double { player.barBeats.marks.first?.at ?? 0 }

    /// Where the cursor stands; where the piece was left until the engine tells it, which it never does with no sound: then
    /// a place chosen since has it at its start, where a new place puts it.
    private var cursor: Double {
        if let left, !arrived { return left }
        return player.ready ? player.tick : player.selection?.lowerBound ?? player.tick
    }

    /// Whether the piece has been brought back to where it was left, or could not be: nothing moves it any more by itself.
    var isBack: Bool { back != .coming }

    /// Where the musician is, to keep as the place the piece was left at; nil while the piece is not back where it was left
    /// before, so that point is not written over by a piece still opening (E-phrase-open-6).
    var leaving: ResumePlace.Now? {
        switch back {
        case .coming: return nil
        case .missed where score.selectionModel.selection == nil && player.tick <= start: return nil
        case .missed, .done: return point.now(cursor: cursor)
        }
    }

    /// Back where the musician stopped (#327): the project's latest resume point, with its place, repeat, speed, hand and
    /// cursor (brief 4.3.15; `ScoreController.arrive`), in the usual notes; nothing with `landed`, a piece
    /// opened at a place of its own. Nothing starts playing. A place the notes no longer hold is said to be gone. Changes the
    /// place, the player, `left` and `back`.
    func resume(landed: Bool = false) async {
        guard !landed, var place = await point.read() else {
            back = .done
            return
        }
        player.tempo.share = point.share(at: place)
        if player.handsHeld.canSeparate { player.sound.hands = place.hands }
        place.at = Self.inPiece(place.at, beats: player.barBeats)
        guard await score.arrive(at: place) else {
            back = .missed
            return
        }
        // The place arrived has turned the repeat on (the model's T9); a place left playing once gets it off again.
        if player.selection != nil, player.cycle != place.loop { player.apply(.cycle) }
        player.apply(.place(place.at))
        if place.passage != nil, score.selectionModel.selection == nil { host?.show(PolkaSessionNotice(text: text["polkaPiece.asLeft.placeGone"])) }
        stands(at: place.at)
        back = .done
    }

    /// The cursor `at` as the piece of these `beats` has it: at its start for one before it, on its last beat for one past
    /// its end, as after a new version of the file with fewer bars.
    nonisolated static func inPiece(_ at: Double, beats: BarBeats) -> Double {
        guard let first = beats.marks.first?.at, let last = beats.marks.last?.at, let end = beats.bars.last?.end else { return at }
        return at < end ? max(at, first) : last
    }

    /// The place is another, or the piece plays: it no longer stands as it was left.
    func ends() {
        left = nil
    }

    private func stands(at cursor: Double) {
        arrived = false
        left = cursor
        guard isAt(cursor) else { return }
        // A player already there tells no change, once what it had yet to tell of the place chosen is told.
        Task {
            try? await Task.sleep(for: PositionReport.toldWithin)
            if left == cursor, isAt(cursor) { arrived = true }
        }
    }

    private func isAt(_ cursor: Double) -> Bool { abs(player.tick - cursor) < 1 }

    private func cursorMoved(to tick: Double) {
        guard let left else { return }
        if abs(tick - left) < 1 {
            arrived = true
        } else if arrived {
            self.left = nil
        }
    }
}
