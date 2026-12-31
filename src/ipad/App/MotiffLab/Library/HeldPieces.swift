import Foundation

/// The pieces of the stack the musician went on from, open out of sight (instruction of 30 December, part 11: «Пока пьеса в стопке, переход
/// к другой её не закрывает»), so each comes back as it stood, its steps to undo too; and what becomes of the piece on the screen as
/// another takes it or the library lies over it. The files of all these are anyone's to write: every change is in them, and a piece whose
/// file somebody else wrote since (a pass of the sync, notes read from its PDF, a label renamed everywhere) is closed with nothing
/// written over it, and opens anew. The one owner of which pieces are open behind; their screens are the root's (PolkaLibraryRoot).
@MainActor
final class HeldPieces: ObservableObject {
    /// How many stay open aside; past it the one left longest ago is closed, as a piece out of the stack is.
    static let most = 12

    /// How many seconds one taken off the stack stays open: «Вернуть» is over by then.
    static let staysAfter = 10

    /// The one left last at the end.
    @Published private(set) var left: [OpenPiece] = []
    /// Whether the piece of a file stays open as another takes the screen: the stack's.
    var stays: (URL) -> Bool = { _ in false }
    /// The piece on the screen is about to go aside: returns once what sounded of it has stopped and a take being recorded is kept.
    var quiets: () async -> Void = {}
    /// The piece asked for is the one open, which may lie under the library.
    var again: () -> Void = {}
    /// A piece opened before it is asked for (PiecesAhead).
    var ahead: (URL) async -> OpenPiece? = { _ in nil }

    /// The open piece that lies in silence under the library, with all of it in its file.
    private var free: Int32?
    /// Those being closed: their screens are there until they are.
    private var closing: Set<Int32> = []
    /// The library's recognition is told the file open or being opened, so it never writes the notes under the screen.
    let reads: (URL?) -> Void
    /// The piece on the screen gave way to the library or another piece: sight-reading is off for the next (`PageViewModel.pieceClosed`).
    private let gone: () -> Void

    init(opened: @escaping (URL?) -> Void, gone: @escaping () -> Void) {
        (reads, self.gone) = (opened, gone)
    }

    // MARK: - The piece on the screen

    /// Another piece, or none, is on the screen in place of `earlier`; a piece itself opened again is no other.
    func shows(_ piece: OpenPiece?, after earlier: OpenPiece?) {
        if piece?.id != earlier?.id { free = nil }
        left.removeAll { $0.id == piece?.id }
        reads(inUse(piece))
        if let earlier, piece.map({ !$0.isSamePiece(as: earlier) }) ?? true { gone() }
        let over = Array(left.dropLast(Self.most))
        if !over.isEmpty { Task { await close(over) } }
    }

    /// The file nobody else writes now: that of `piece`, on the screen or sounding under the library.
    func inUse(_ piece: OpenPiece?) -> URL? {
        piece.flatMap { $0.id == free ? nil : $0.file }
    }

    /// `piece` lies silent under the library: once everything of it is in its file, `still` so, that file is free. False where it is not.
    func frees(_ piece: OpenPiece, while still: () -> Bool) async -> Bool {
        await PieceFileKeeper.shared.settled(piece.id)
        guard still() else { return false }
        free = piece.id
        reads(nil)
        return true
    }

    /// `piece` comes back from under the library: whether it is still what its file has, and its file its own again.
    func takes(_ piece: OpenPiece) -> Bool {
        guard PieceFileKeeper.shared.isOwn(piece.id) else { return false }
        free = nil
        reads(piece.file)
        return true
    }

    // MARK: - From one piece to another

    /// The piece of `file` as it stands open, `shown` or aside; nil where none is, or its file has changed under it.
    func piece(of file: URL, shown: OpenPiece?) -> OpenPiece? {
        let open = (left + [shown].compactMap { $0 }).last { $0.file?.standardizedFileURL == file.standardizedFileURL && !closing.contains($0.id) }
        return open.flatMap { PieceFileKeeper.shared.isOwn($0.id) ? $0 : nil }
    }

    /// `earlier` gives the screen up to the piece of `file`: one of the stack stays open aside, all of it in its file; any other is closed,
    /// and one a later build saved, which has no work of theirs to keep.
    func giveWay(_ earlier: OpenPiece, to file: URL?) async {
        guard let own = earlier.file, own.standardizedFileURL != file?.standardizedFileURL, stays(own), !earlier.readOnly, PieceFileKeeper.shared.isOwn(earlier.id) else {
            return await close([earlier])
        }
        await quiets()
        await PieceFileKeeper.shared.settled(earlier.id)
        left.removeAll { $0.id == earlier.id }
        left.append(earlier)
    }

    /// Returns once `sounds` no more, a third of a second at most: a player tells that it stopped a moment later, and where is kept then.
    static func silence(_ sounds: () -> Bool) async {
        for _ in 0..<10 where sounds() { try? await Task.sleep(for: .milliseconds(33)) }
    }

    /// The piece of `file` is to be opened anew: those open aside with that file, another's by now, are closed first.
    func opensAnew(_ file: URL) async {
        await close(left.filter { $0.file?.standardizedFileURL == file.standardizedFileURL })
    }

    /// The pieces aside that are of the stack no more are closed, as any piece left is.
    func closeThoseOut() async {
        await close(left.filter { $0.file.map(stays) != true })
    }

    /// The pieces aside whose file somebody else wrote, or took away, are closed; whether `open`, free under the library, is one to close too.
    func closeChanged(under open: OpenPiece?) async -> Bool {
        await close(left.filter { !PieceFileKeeper.shared.isOwn($0.id) })
        return open.map { $0.id == free && !PieceFileKeeper.shared.isOwn($0.id) } ?? false
    }

    /// Closed with every change in its file; one out of sight, whose file somebody else wrote since, writes nothing there.
    func close(_ pieces: [OpenPiece]) async {
        for piece in pieces where !closing.contains(piece.id) {
            closing.insert(piece.id)
            let isOut = piece.id == free || left.contains { $0.id == piece.id }
            if isOut, !PieceFileKeeper.shared.isOwn(piece.id) { PieceFileKeeper.discard(piece: piece.id) }
            await ClosedPieces.close(piece.id)
            left.removeAll { $0.id == piece.id }
            closing.remove(piece.id)
        }
    }
}
