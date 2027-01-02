/// The sound's one cursor beside the stylus (canvas ST-01; design/polka/behavior.ru.md, 4.11.9): where a touch of the sheet
/// found it, for the palm's touch just before the stylus to be put back (StylusHand; the place is PalmTouches').
@MainActor
struct PolkaPalm {
    private let session: PolkaPieceSession

    init(_ session: PolkaPieceSession) {
        self.session = session
    }

    /// The cursor held by a touch (`PlayheadGesture`): led as it goes. The palm beside the stylus takes none, and one it took
    /// just before the stylus is let go where it stood. Changes the cursor.
    func leads(_ gesture: PlayheadGesture) {
        let hand = session.score.stylus.hand
        if case .grab = gesture {
            guard !hand.rests else { return }
            let stood = session.player.tick
            hand.did { [weak player = session.player] in
                guard let player else { return }
                let held = player.drag != nil
                player.handle(.place(stood))
                player.handle(.release)
                if !held { player.apply(.place(stood)) }
            }
        }
        session.player.handle(gesture)
        session.syncPlayheads()
    }

    /// Before a touch chooses `place` (nil: not known): what brings the cursor back where the touch moved it, with the
    /// place before when that comes back too (true), and takes the touch's notice and the way back it left away. Changes the cursor, the notice
    /// and the way back.
    func cursorStands(before place: Range<Double>?) -> @MainActor (Bool) -> Void {
        let notice = session.notice
        let way = session.wayBack.way
        let stood = session.wayBack.cursor.stands(before: place, at: session.player.tick, now: .now)
        return { [weak session] placeToo in
            guard let session else { return }
            if session.notice != notice { session.closeNotice() }
            session.wayBack.takeBack(to: way)
            guard session.wayBack.cursor.moved else { return }
            if placeToo { session.wayBack.cursor.bringBack(to: stood) } else { session.player.apply(.place(stood)) }
        }
    }
}
