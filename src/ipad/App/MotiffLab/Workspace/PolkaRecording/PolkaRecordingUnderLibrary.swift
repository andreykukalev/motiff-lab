import Combine

/// A recording's screen out of sight: under the library, where its sound goes on (PolkaLibrarySound), or aside, another piece on the
/// screen.
@MainActor
final class PolkaRecordingUnderLibrary: PolkaLibrarySounding {
    private let session: PolkaRecordingSession

    init(_ session: PolkaRecordingSession) {
        self.session = session
    }

    var piece: OpenPiece { session.piece }
    var soundChanges: AnyPublisher<Bool, Never> { session.player.$state.map { $0 == .playing }.eraseToAnyPublisher() }

    func stands(_ now: PolkaPieceStand) {
        session.player.stands(now == .aside)
        if now == .shown {
            session.hearing.wake(.screen)
            session.probe()
        } else {
            session.hearing.rest(.screen)
            session.left.keep()
            session.turns.end()
        }
    }

    func pause() {
        if session.player.state == .playing { session.player.apply(.press) }
    }
}
