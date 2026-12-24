import Foundation

/// When a change of where the musician is is kept, so that an app closed at any moment opens there (E-save-2): soon after
/// it, with what changes meanwhile (`ResumePlace.settled`); while the sound goes on, whose cursor always moves, not before
/// `ResumePlace.whileSounding`; and at once when asked (`now`). What is kept, and where, is its owner's (`keep`): the
/// notes' PolkaPieceResume and a recording's RecordingLeftPlace.
@MainActor
final class KeepingSoon {
    /// Keeps what there is to keep.
    var keep: @MainActor () -> Void = {}
    /// The keeping of the changes made since the last, on its way.
    private var due: Task<Void, Never>?

    /// Something changed: it is kept in its time.
    func changed(sounding: Bool) {
        guard due == nil else { return }
        due = Task { [weak self] in
            try? await Task.sleep(for: sounding ? ResumePlace.whileSounding : ResumePlace.settled)
            if !Task.isCancelled { self?.now() }
        }
    }

    /// Kept at once, and nothing is on its way.
    func now() {
        stop()
        keep()
    }

    /// Nothing is on its way.
    func stop() {
        due?.cancel()
        due = nil
    }
}
