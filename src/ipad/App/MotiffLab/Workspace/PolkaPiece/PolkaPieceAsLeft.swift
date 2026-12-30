import Combine
import Foundation

/// What a piece opened as it was left asks of the piece screen's session (PolkaPieceSession is it): a notice shown over
/// the notes, and the place left kept for the way back.
@MainActor
protocol PolkaAsLeftHost: AnyObject {
    /// A message on the piece's line, told to VoiceOver.
    func show(_ shown: PolkaSessionNotice)
    /// «С начала пьесы» is about to take the place off and the cursor from `cursor`: the shelf's way back leads there.
    func leavesForStart(cursor: Double)
}

/// «Повтор» as the musician has it (PolkaPlaceRepeat is it): the player's, but in the window «Падающие ноты», where the
/// place always repeats.
@MainActor
protocol PolkaOwnRepeat: AnyObject {
    /// The musician's while the window holds the repeat on; nil outside it, where the player's is theirs.
    var ownRepeat: Bool? { get }
    /// «Повтор» as it was comes back: the player's, or in the window what it is again as that closes. Moves no cursor there.
    func takeRepeat(_ on: Bool)
}

/// A piece already played, opened as the musician left it (Andrei's assignment of 29.12; canvas NT-01): the place, the
/// repeat, the speed, the hand and the cursor back with no sound, and the shelf's middle asks where to begin (`asking`;
/// PolkaWhereToBegin): to go on, or from the piece's start, which clears the place and puts the cursor there; the shelf's way
/// back then leads to both (PolkaWayBack). The one owner of what was left and of whether that is answered; the resume point itself
/// is `point`'s.
@MainActor
final class PolkaPieceAsLeft: ObservableObject {
    /// How the piece was left: its place, nil with none, and its cursor.
    struct Left: Equatable {
        var place: Range<Double>?
        var cursor: Double
    }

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
    /// How the piece was left, while it stands so; nil once the place or the cursor is another, and for a piece at its
    /// start with no place.
    @Published private(set) var left: Left?
    /// The musician has said where to begin, or touched the notes: the question does not come again.
    @Published private var answered = false
    /// How the piece was left, while the shelf asks where to begin; nil when it does not.
    var asking: Left? { answered ? nil : left }
    /// Whether it asks, as it changes.
    var asks: AnyPublisher<Bool, Never> { $left.combineLatest($answered).map { $0 != nil && !$1 }.removeDuplicates().eraseToAnyPublisher() }
    /// «С начала» is clearing the place: the way back has it already (`leavesForStart`).
    private(set) var clearing = false
    weak var host: PolkaAsLeftHost?
    weak var repeats: PolkaOwnRepeat?
    /// The engine has told the cursor where the piece was left: from then another cursor is the musician's.
    private var arrived = false
    private var back = Return.coming
    private let score: ScoreController
    private let player: Player
    private let text: UIText
    private var following: Set<AnyCancellable> = []

    init(point: PolkaPieceResume, score: ScoreController, player: Player, text: UIText) {
        self.point = point
        self.score = score
        self.player = player
        self.text = text
    }

    /// What follows the cursor and the places the musician chooses. Once, from the session's `wire`.
    func wire() {
        player.$tick.removeDuplicates().sink { [weak self] tick in self?.cursorMoved(to: tick) }.store(in: &following)
        score.selectionModel.chose.sink { [weak self] in self?.answer() }.store(in: &following)
    }

    /// Where the piece starts: its pickup, or its first bar.
    var start: Double { player.barBeats.marks.first?.at ?? 0 }

    /// Where the cursor stands; where the piece was left until the engine tells it, which it never does with no sound: then
    /// a place chosen since has it at its start, where a new place puts it.
    private var cursor: Double {
        if let left, !arrived { return left.cursor }
        return player.ready ? player.tick : player.selection?.lowerBound ?? player.tick
    }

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
    /// opened at a place of its own. Not `asks`, where to begin is chosen already (a label's walk). Nothing starts playing. A
    /// place the notes no longer hold is said to be gone. Changes the place, the player, `left`, `asking` and `back`.
    func resume(landed: Bool = false, asks: Bool = true) async {
        if !asks { answered = true }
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
        if player.selection != nil { repeats?.takeRepeat(place.loop) }
        player.apply(.place(place.at))
        let chosen = score.selectionModel.selection.map { $0.onset..<$0.end }
        if place.passage != nil, chosen == nil { host?.show(PolkaSessionNotice(text: text["polkaPiece.asLeft.placeGone"])) }
        if chosen != nil || place.at > start { stands(Left(place: chosen, cursor: place.at)) }
        back = .done
    }

    /// The cursor `at` as the piece of these `beats` has it: at its start for one before it, on its last beat for one past
    /// its end, as after a new version of the file with fewer bars.
    nonisolated static func inPiece(_ at: Double, beats: BarBeats) -> Double {
        guard let first = beats.marks.first?.at, let last = beats.marks.last?.at, let end = beats.bars.last?.end else { return at }
        return at < end ? max(at, first) : last
    }

    /// The question is answered by a touch of the notes or a place chosen, the one the piece was left at too: the usual middle
    /// of the shelf comes. Changes `asking`.
    func answer() {
        if asking != nil { answered = true }
    }

    /// «Продолжить»: all stays as it came back, no sound, and the notes are at the cursor. Changes `asking`.
    func goOn() {
        guard let left = asking else { return }
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        answered = true
        Task { await score.reveal(left.cursor) }
    }

    /// «С начала»: no place, the cursor and the notes at the piece's start, no sound. The way back leads to where it stood.
    /// Changes the place, the sound's position and `asking`.
    func toStart() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        answered = true
        host?.leavesForStart(cursor: cursor)
        left = nil
        clearing = true
        score.clearSelection()
        clearing = false
        player.apply(.place(start))
        Task { await score.reveal(start) }
    }

    /// The place is another, or the piece plays: it no longer stands as it was left.
    func ends() {
        if left != nil { left = nil }
    }

    private func stands(_ now: Left) {
        arrived = false
        left = now
        guard isAt(now.cursor) else { return }
        // A player already there tells no change, once what it had yet to tell of the place chosen is told.
        Task {
            try? await Task.sleep(for: PositionReport.toldWithin)
            if left == now, isAt(now.cursor) { arrived = true }
        }
    }

    private func isAt(_ cursor: Double) -> Bool { abs(player.tick - cursor) < 1 }

    private func cursorMoved(to tick: Double) {
        guard let left else { return }
        if abs(tick - left.cursor) < 1 {
            arrived = true
        } else if arrived {
            self.left = nil
        }
    }
}
