import SwiftUI

/// «Сделать основными» (brief 4.13.4; canvas B-23): other notes of the open piece become its main ones, and it opens again on them in its
/// place, at the bar they were looked at. The musician's phrases, bookmarks and labels follow the music by its bars (VIEW-11), what else
/// was marked in the notes until now waits with them, and what was done is told with the way back (`bringBack`). The library's root
/// owns it, for the piece's screen goes meanwhile.
@MainActor
final class PolkaMainNotes: ObservableObject {
    private struct Made {
        let file: URL
        /// The piece's number until it opened again.
        let from: Int32
        let landing: PolkaPieceLanding
        /// The piece's file as it was, and its main notes until then.
        let before: String
        let was: String
        /// What the piece had right after the change.
        let materials: Set<String>
        var landed = false
    }

    /// Main notes are being changed now.
    @Published private(set) var making = false
    private var made: Made?
    private let library: LibraryModel

    init(library: LibraryModel) {
        self.library = library
    }

    /// How the piece opened again on its new main notes begins; nil for any other opening.
    func landing(of piece: OpenPiece) -> PolkaPieceLanding? {
        guard let made, !made.landed, made.file == piece.file, made.from != piece.id else { return nil }
        return made.landing
    }

    func landed(_ piece: OpenPiece) {
        if landing(of: piece) != nil { made?.landed = true }
    }

    /// `notes` made the main ones of the piece of `session`, which opens again at `tick` of them; false where they could not be, and
    /// all is as it was. What the file does not hold yet is written first, for the piece opens again from it; where the change could not be
    /// written, the piece opens as the file has it, and says so.
    func make(_ notes: SourceLayers.Notes, of session: PolkaPieceSession, at tick: Double) async -> Bool {
        guard !making, let file = session.piece.file else { return false }
        making = true
        defer { making = false }
        await rest(session)
        let place = session.player.tick
        guard await isKept(session.piece.id, file), let swapped = await swap(session.piece.id, to: notes.id, file) else {
            goOn(session)
            return false
        }
        let landing = PolkaPieceLanding.madeMain(at: swapped.kept ? tick : place, told: swapped.kept ? Self.told(swapped.words) : Self.notKept(session.text))
        made = Made(file: file, from: session.piece.id, landing: landing, before: swapped.before, was: swapped.was, materials: swapped.materials)
        await reopen(session.piece)
        return true
    }

    /// The way back: the notes before are the main ones again. The file comes back as it was; with work done in the piece since, or another
    /// source in it, the notes change places once more instead, and the work follows them.
    func bringBack(from session: PolkaPieceSession) {
        guard !making, let made, made.file == session.piece.file else { return }
        making = true
        self.made = nil
        Task {
            defer { making = false }
            let (id, place) = (session.piece.id, session.player.tick)
            await rest(session)
            guard await isKept(id, made.file), let back = await restore(made, id) else {
                session.show(Self.notKept(session.text))
                return goOn(session)
            }
            if !back {
                self.made = Made(file: made.file, from: id, landing: .madeMain(at: place, told: Self.notKept(session.text)), before: made.before,
                                 was: made.was, materials: made.materials)
            }
            await reopen(session.piece)
            // Written once more as of now, so that the piece online takes it for the newer.
            if let piece = library.piece, piece.file == made.file { try? await ProjectFiles.save(piece: piece.id, to: made.file) }
        }
    }

    // MARK: - The steps

    /// Everything of the piece is in its file, where the musician is too, and from here on that is not followed.
    private func rest(_ session: PolkaPieceSession) async {
        session.offers.asLeft.point.leave(session.leavingNow())
        await PieceFileKeeper.shared.settled(session.piece.id)
    }

    /// The whole piece as it is now is in its file: what the disk refused before is only in music-core until then.
    private func isKept(_ piece: Int32, _ file: URL) async -> Bool {
        (try? await ProjectFiles.save(piece: piece, to: file)) != nil
    }

    /// The notes before are the main ones in the file of the open piece `id`, or it is as it was (false: the disk refused them); nil where
    /// music-core refused them. A piece whose file comes back is closed first, so that nothing of it is written over that file.
    private func restore(_ made: Made, _ id: Int32) async -> Bool? {
        let sources = SourcesController(piece: id, file: made.file)
        guard await sources.refresh() else { return nil }
        if PieceEdits.shared.isWorked(id) || Self.materials(sources.layers) != made.materials {
            return await swap(id, to: made.was, made.file)?.kept
        }
        await ClosedPieces.close(id)
        return (try? Data(made.before.utf8).write(to: made.file, options: .atomic)) != nil
    }

    private static func materials(_ layers: SourceLayers) -> Set<String> {
        Set(layers.originals.filter { !$0.isRemoved }.map(\.id) + layers.notes.map(\.id))
    }

    /// The piece stays on the screen as it was.
    private func goOn(_ session: PolkaPieceSession) {
        session.offers.asLeft.point.stays { [weak session] in session?.leavingNow() }
    }

    /// The notes `id` made the main ones of the open `piece`, with the file before, the main notes until now, the words of what followed the
    /// music, what the piece has then and whether its file holds it; nil where music-core refused it.
    private func swap(_ piece: Int32, to id: String, _ file: URL) async -> (before: String, was: String, words: String, materials: Set<String>, kept: Bool)? {
        let sources = SourcesController(piece: piece, file: file)
        guard await sources.refresh(), let was = sources.layers.working, let notes = sources.layers.notes.first(where: { $0.id == id }) else { return nil }
        await sources.makeWorking(notes)
        guard let toast = SourcesHandover.toast(for: file), case .restore(let before) = toast.undo else { return nil }
        await sources.refresh()
        return (before, was, toast.text, Self.materials(sources.layers), await isKept(piece, file))
    }

    /// The piece opens again from its file. Where it did not, its screen shows notes that are no longer its main ones, and goes.
    private func reopen(_ piece: OpenPiece) async {
        await library.reopen(piece)
        if library.piece?.id == piece.id { library.piece = nil }
        if library.piece == nil { made = nil }
    }

    /// «Теперь основные ноты: запись.m4a.», and what followed the music.
    nonisolated static func told(_ words: String) -> PolkaSessionNotice {
        let parts = words.components(separatedBy: " · ")
        let followed = parts.dropFirst().joined(separator: " · ")
        return PolkaSessionNotice(text: parts[0], detail: followed.isEmpty ? nil : followed.prefix(1).uppercased() + followed.dropFirst(), offer: .bringMainBack)
    }

    private static func notKept(_ text: UIText) -> PolkaSessionNotice {
        PolkaSessionNotice(text: text["polkaRecording.saved.told.failed"], detail: text["polkaRecording.saved.told.failed.more"])
    }
}

private struct PolkaMainNotesKey: EnvironmentKey {
    static let defaultValue: PolkaMainNotes? = nil
}

extension EnvironmentValues {
    /// What makes other notes the piece's main ones; nil where no library is behind the screen.
    var polkaMainNotes: PolkaMainNotes? {
        get { self[PolkaMainNotesKey.self] }
        set { self[PolkaMainNotesKey.self] = newValue }
    }
}
