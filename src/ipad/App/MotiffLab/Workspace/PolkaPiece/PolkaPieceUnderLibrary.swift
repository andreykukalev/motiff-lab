import Combine

/// The notes' screen out of sight: under the library, where their sound and a take being recorded go on (PolkaLibrarySound), or aside,
/// another piece on the screen.
@MainActor
final class PolkaPieceUnderLibrary: PolkaLibrarySounding {
    private let session: PolkaPieceSession
    private var score: ScoreController { session.score }
    private var takes: PolkaTakes { session.tools.takes }

    init(_ session: PolkaPieceSession) {
        self.session = session
    }

    var piece: OpenPiece { session.piece }
    var soundChanges: AnyPublisher<Bool, Never> {
        session.player.$state.map { $0 == .playing }.combineLatest(takes.taken) { $0 || $1 }.eraseToAnyPublisher()
    }

    /// Out of sight a take that is heard stops, the metronome clicks no more by itself, and the page takes no keys, which are another
    /// screen's. Aside a take being recorded is kept as it is, and the sound rests.
    func stands(_ now: PolkaPieceStand) {
        let aside = now == .aside
        if now != .shown {
            takes.stopPlaying()
            if aside {
                takes.leave()
                score.lines.leave()
            }
            if aside || (session.player.state == .stopped && takes.run.stage == .none) { Metronome.shared.stop() }
        }
        session.player.rests(aside)
        // A draft over the notes goes out of sight with them: its sound stops where it is, for the library shows only the piece's.
        session.tools.drafts.open?.sound.player.rests(now != .shown)
        score.away = now != .shown
        rollRests(aside)
        guard now == .shown else { return score.rest.goesAside() }
        score.rest.comesBack()
        score.penModel.steps.goOn()
        session.probe()
    }

    /// The falling notes' page goes with the screen; back, it is made at once where the window shows it, else once the sheet is drawn.
    private func rollRests(_ on: Bool) {
        let window = session.tools.window, roll = window.falling.roll
        if on || window.open { return roll.rests(on) }
        Task { [score] in
            try? await Task.sleep(for: .seconds(1))
            if !score.away { roll.rests(false) }
        }
    }

    func sleep() {
        Task { [rest = score.rest] in await rest.sleep() }
    }

    func pause() {
        session.stopSound()
    }

    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> { takes.plaque(session.text, open: open) }
    var takeFailures: AnyPublisher<String, Never> { takes.failures(session.text) }
}

/// A PDF alone has no sound to go on, only a take being recorded; the metronome beside it stops as the pages go out of sight.
extension PolkaPdfSession: PolkaLibrarySounding {
    var soundChanges: AnyPublisher<Bool, Never> { takes?.taken ?? Just(false).eraseToAnyPublisher() }

    func stands(_ now: PolkaPieceStand) {
        guard now != .shown else {
            stylus.writes.steps.goOn()
            if notes == nil { Metronome.shared.load(piece: pdf.projectId) }
            return probe()
        }
        pdf.keepView()
        takes?.stopPlaying()
        if now == .aside { takes?.leave() }
        if takes?.run.stage ?? .none == .none { Metronome.shared.stop() }
    }

    func pause() {}

    func plaque(open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> {
        takes?.plaque(text, open: open) ?? Just(nil).eraseToAnyPublisher()
    }

    var takeFailures: AnyPublisher<String, Never> { takes?.failures(text) ?? Empty().eraseToAnyPublisher() }
}

private extension PolkaTakes {
    /// Whether a take is counted, recorded or stands.
    var taken: AnyPublisher<Bool, Never> { run.$stage.map { $0 != .none }.removeDuplicates().eraseToAnyPublisher() }

    func failures(_ text: UIText) -> AnyPublisher<String, Never> { $problem.compactMap { $0?.said(text) }.eraseToAnyPublisher() }

    func plaque(_ text: UIText, open: @escaping () -> Void) -> AnyPublisher<PolkaFramePlaque?, Never> {
        taken.map { [weak self] on -> PolkaFramePlaque? in
            guard on, let self else { return nil }
            return PolkaFramePlaque(PolkaTakePlaque(takes: self, made: nil, text: text, open: open))
        }.eraseToAnyPublisher()
    }
}
