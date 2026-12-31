import Foundation

/// The open piece opened again from its file, after a change its screen cannot follow: other notes its main ones, a PDF where it had none.
/// Everything the piece holds goes into the file first, and the screen that comes is told what it begins with (`landing`). The library's
/// root owns it, for the piece's screen goes meanwhile; each who changes the piece (PolkaMainNotes, PolkaMaterialsKeeper) goes through it,
/// and so does the reading of its PDF, whose notes are in the file already (`show`).
@MainActor
final class PolkaPieceReopening {
    private struct Again {
        let file: URL
        /// The piece's number until it opened again.
        let from: Int32
        let landing: PolkaPieceLanding
    }

    let library: LibraryModel
    /// The main notes of the piece on the screen, which keep where the musician is; nil for a piece without notes.
    weak var notes: PolkaPieceSession?
    /// Whether the piece lies under the library, where only the musician brings a screen back; the root's.
    var isUnderLibrary: (OpenPiece) -> Bool = { _ in false }
    private var again: Again?
    /// The openings one after another, for two may meet: the musician brings notes back just as those read from the PDF show.
    private let turns = InkQueue()

    init(library: LibraryModel) {
        self.library = library
    }

    /// How `piece`, opened again, begins; nil for any other opening.
    func landing(of piece: OpenPiece) -> PolkaPieceLanding? {
        guard let again, again.file == piece.file, again.from != piece.id else { return nil }
        return again.landing
    }

    func landed(_ piece: OpenPiece) {
        if landing(of: piece) != nil { again = nil }
    }

    /// Runs `change`, which rests a piece and opens it again, once the opening before has ended. Never within another: it would wait for itself.
    func inTurn(_ change: @escaping @MainActor () async -> Bool) async -> Bool {
        await turns.answer(change)
    }

    /// The same on the piece as it is open then, `piece` or itself opened again since; false once it is left.
    func inTurn(_ piece: OpenPiece, _ change: @escaping @MainActor (OpenPiece) async -> Bool) async -> Bool {
        await inTurn { [library] in
            guard let open = library.piece, open.id == piece.id || open.isSamePiece(as: piece) else { return false }
            return await change(open)
        }
    }

    /// `piece` opened again since, so its screen is of the past.
    func isPast(_ piece: OpenPiece) -> Bool {
        library.piece.map { $0.id != piece.id && $0.isSamePiece(as: piece) } ?? false
    }

    /// `piece`, whose file has the notes just read from its PDF, opened again in its turn; not where it opened again before that. Where it
    /// does not open, it stays as it was.
    func show(_ piece: OpenPiece) {
        turns.then { [self] in
            guard library.piece?.id == piece.id else { return }
            InkJournal.forget([InkJournal.notes])
            await rest(piece)
            await library.reopen(piece)
            if library.piece?.id == piece.id { goOn(piece) }
        }
    }

    /// Everything of `piece` is in its file, where the musician is too, and from here on that is not followed and nothing is written on it.
    func rest(_ piece: OpenPiece) async {
        if let notes = notes(of: piece) { notes.offers.asLeft.point.leave(notes.leavingNow()) }
        await PieceFileKeeper.shared.rest(piece.id)
    }

    /// `piece` stays on the screen as it was.
    func goOn(_ piece: OpenPiece) {
        PieceFileKeeper.shared.goOn(piece.id)
        guard let notes = notes(of: piece) else { return }
        notes.offers.asLeft.point.stays { [weak notes] in notes?.leavingNow() }
    }

    /// The whole piece as it is now is in its file: what the disk refused before is only in music-core until then.
    func isKept(_ piece: OpenPiece) async -> Bool {
        guard let file = piece.file else { return false }
        return (try? await ProjectFiles.save(piece: piece.id, to: file)) != nil
    }

    /// The piece opens again from its file, on `landing`. Where it did not, its screen shows what the piece no longer is, and goes: false.
    /// `sameNotes`: its main notes are none others, only gone or back, so the pen's steps in them go on; those on its PDF always do.
    @discardableResult
    func reopen(_ piece: OpenPiece, on landing: PolkaPieceLanding? = nil, sameNotes: Bool = false) async -> Bool {
        if !sameNotes { InkJournal.forget([InkJournal.notes]) }
        if let file = piece.file, let landing { again = Again(file: file, from: piece.id, landing: landing) }
        await library.reopen(piece)
        if library.piece?.id == piece.id { library.piece = nil }
        if library.piece == nil { again = nil }
        return library.piece != nil
    }

    /// The same for a piece under the library: its screen stays there, sounding or not, and opens anew once it is asked for.
    func outgrow(_ piece: OpenPiece) async {
        PieceFileKeeper.shared.outgrown(piece.id)
        await library.reload()
    }

    /// Runs `change` with the file of `piece` its own: under the library in silence that is anyone's to write (HeldPieces). False where
    /// somebody has written it since.
    func holding(_ piece: OpenPiece, _ change: () async -> Bool) async -> Bool {
        let held = library.held
        guard held.inUse(piece) == nil else { return await change() }
        guard held.takes(piece) else { return false }
        let done = await change()
        _ = await held.frees(piece) { isUnderLibrary(piece) }
        return done
    }

    private func notes(of piece: OpenPiece) -> PolkaPieceSession? {
        notes?.piece.id == piece.id ? notes : nil
    }
}
