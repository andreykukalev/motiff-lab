import Foundation

/// The open piece opened again from its file, after a change its screen cannot follow: other notes its main ones, a PDF where it had none.
/// Everything the piece holds goes into the file first, and the screen that comes is told what it begins with (`landing`). The library's
/// root owns it, for the piece's screen goes meanwhile; each who changes the piece (PolkaMainNotes, PolkaMaterialsKeeper) goes through it.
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
    private var again: Again?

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

    /// Everything of `piece` is in its file, where the musician is too, and from here on that is not followed.
    func rest(_ piece: OpenPiece) async {
        if let notes = notes(of: piece) { notes.offers.asLeft.point.leave(notes.leavingNow()) }
        await PieceFileKeeper.shared.settled(piece.id)
    }

    /// `piece` stays on the screen as it was.
    func goOn(_ piece: OpenPiece) {
        guard let notes = notes(of: piece) else { return }
        notes.offers.asLeft.point.stays { [weak notes] in notes?.leavingNow() }
    }

    /// The whole piece as it is now is in its file: what the disk refused before is only in music-core until then.
    func isKept(_ piece: OpenPiece) async -> Bool {
        guard let file = piece.file else { return false }
        return (try? await ProjectFiles.save(piece: piece.id, to: file)) != nil
    }

    /// The piece opens again from its file, on `landing`. Where it did not, its screen shows what the piece no longer is, and goes: false.
    @discardableResult
    func reopen(_ piece: OpenPiece, on landing: PolkaPieceLanding? = nil) async -> Bool {
        if let file = piece.file, let landing { again = Again(file: file, from: piece.id, landing: landing) }
        await library.reopen(piece)
        if library.piece?.id == piece.id { library.piece = nil }
        if library.piece == nil { again = nil }
        return library.piece != nil
    }

    private func notes(of piece: OpenPiece) -> PolkaPieceSession? {
        notes?.piece.id == piece.id ? notes : nil
    }
}
