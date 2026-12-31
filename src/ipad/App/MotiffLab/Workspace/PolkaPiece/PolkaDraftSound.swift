import Combine
import Foundation

/// The sound of the draft's sheet: a player of its own for the row chosen or for the two compared, which sounds round and round («Повтор») from its start. Another
/// row takes its place without a stop, at the same bar where both go by the same bars. The hands, the repeat and the place stay
/// from row to row; the tempo's share is the piece's and goes back to it (`PolkaDraft`). The shelf observes this, not the player,
/// which reports its position 30 times a second.
@MainActor
final class PolkaDraftSound: ObservableObject {
    let player = Player()
    @Published private(set) var playing = false
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    @Published private(set) var repeating = true
    @Published private(set) var hands = PlayerHands.both
    @Published private(set) var handsApart = false
    /// The piece the draft is of, and the draft.
    private let piece: Int32
    private let draft: String
    /// What is in the player; nil before the first row.
    @Published private(set) var heard: PolkaDraftHeard?
    /// The number music-core opened its notes under, and which of what was `turned` to it is.
    @Published private(set) var open: (piece: Int32, turn: Int)?
    /// How many times something was asked for.
    private(set) var turned = 0
    /// How many rows are on their way to the player, and whether the last of them is to sound as it comes.
    private var coming = (rows: 0, sounds: false)
    private var closed = false
    /// One row after another, however fast they are chosen.
    private let steps = InkQueue()

    init(piece: Int32, draft: String) {
        self.piece = piece
        self.draft = draft
        player.$state.map { $0 == .playing }.removeDuplicates().assign(to: &$playing)
        player.$ready.removeDuplicates().assign(to: &$ready)
        player.$soundFailed.removeDuplicates().assign(to: &$failed)
        player.$cycle.removeDuplicates().assign(to: &$repeating)
        player.$sound.map(\.hands).removeDuplicates().assign(to: &$hands)
        player.$handsHeld.map(\.canSeparate).removeDuplicates().assign(to: &$handsApart)
    }

    /// Why nothing can sound yet, in `text`'s words; nil when it can.
    func waits(_ text: UIText) -> String? {
        if failed { return text["polkaPiece.soundFailed"] }
        return ready ? nil : text["polkaPiece.soundLoading.short"]
    }

    /// What is `asked` for of the `place` sounds from here on, playing on if the one before played; `plays`: from its start or where it stood.
    /// Read again too when its notes changed.
    func turn(to asked: PolkaDraftChoice.Asked, of place: String, plays: Bool = false) {
        coming.rows += 1
        turned += 1
        let turn = turned
        if plays { coming.sounds = true }
        steps.then { [weak self] in
            guard let self, !closed else { return }
            let came = await take(asked, of: place, turn)
            coming.rows -= 1
            guard coming.rows == 0, !closed else { return }
            failed = !came || player.soundFailed
            // A row that did not come is not heard under another's name: what sounds stops.
            if came ? coming.sounds && !playing : playing { player.apply(.press) }
            coming.sounds = false
        }
    }

    /// The notes asked for in the player, in place of those before; false when they could not be read, the player as it was.
    private func take(_ asked: PolkaDraftChoice.Asked, of place: String, _ turn: Int) async -> Bool {
        let inTurn = asked.beside == nil ? nil : asked.turns.rawValue
        guard let answer = await PieceCore(piece: piece).openVariant(asked.row.variant, of: draft, place: place, inTurn: inTurn, offer: asked.row.offer).value else { return false }
        let opened = answer.piece, next = PolkaDraftHeard(asked, turns: answer.turns)
        if open == nil {
            await player.load(piece: opened)
        } else {
            await player.reload(piece: opened) {
                let on = next.after(heard, at: player.tick)
                heard = on
                return (0..<Double(on.end), on.from)
            }
        }
        // The sheet went meanwhile, or its notes were not read: nobody holds this number.
        guard !closed, player.piece == opened else {
            await Self.close(opened)
            return false
        }
        let before = open
        if before == nil {
            player.hold(selection: 0..<Double(next.end))
            heard = next
        }
        open = (opened, turn)
        if let before { await Self.close(before.piece) }
        return !closed
    }

    /// Play or pause. While a row is on its way what sounds stops at once, and else it is kept whether the row is to sound.
    func press() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        if coming.rows == 0 || playing {
            coming.sounds = false
            player.apply(.press)
        } else {
            coming.sounds.toggle()
        }
    }

    /// On to the tick `own` of the `row`, in its turn when two are compared; where it is not heard it stays.
    func seek(to own: Double, of row: PolkaDraftRow) {
        if let at = heard?.place(own, of: row) { player.apply(.seekInLoop(at)) }
    }

    /// Another sound takes over: this one stops where it is.
    func pause() {
        coming.sounds = false
        if playing { player.apply(.press) }
    }

    func toggleRepeat() {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        player.apply(.cycle)
    }

    /// The sheet goes: the sound stops and music-core lets the row's notes go.
    func close() {
        guard !closed else { return }
        closed = true
        player.shutdown()
        if let open { Task { await Self.close(open.piece) } }
        open = nil
    }

    private static func close(_ piece: Int32) async {
        await MusicCore.run { _ = MusicCore.close(piece: piece) }
    }
}
