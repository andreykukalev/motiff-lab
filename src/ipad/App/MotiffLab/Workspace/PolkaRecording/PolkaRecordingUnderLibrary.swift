import Combine

/// A recording's sound going on under the library (PolkaLibrarySound): what the library asks of the recording's screen.
@MainActor
final class PolkaRecordingUnderLibrary: PolkaLibrarySounding {
    private let session: PolkaRecordingSession

    init(_ session: PolkaRecordingSession) {
        self.session = session
    }

    var piece: OpenPiece { session.piece }
    var soundChanges: AnyPublisher<Bool, Never> { session.player.$state.map { $0 == .playing }.eraseToAnyPublisher() }

    func covered(byLibrary: Bool) {
        guard byLibrary else { return }
        session.left.keep()
        session.turns.end()
    }

    func pause() {
        if session.player.state == .playing { session.player.apply(.press) }
    }
}
