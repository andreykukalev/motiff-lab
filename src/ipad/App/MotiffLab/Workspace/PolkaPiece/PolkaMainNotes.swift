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
    /// all is as it was. Where the file could not be written the piece opens as the file has it, and says so.
    func make(_ notes: SourceLayers.Notes, of session: PolkaPieceSession, at tick: Double) async -> Bool {
        guard !making, let file = session.piece.file else { return false }
        making = true
        defer { making = false }
        await rest(session)
        let place = session.player.tick
        guard let swapped = await swap(session.piece.id, to: notes.id, file) else {
            goOn(session)
            return false
        }
        let kept = (try? await ProjectFiles.save(piece: session.piece.id, to: file)) != nil
        let told = kept ? Self.told(swapped.words) : Self.notKept(session.text)
        made = Made(file: file, from: session.piece.id, landing: .madeMain(at: kept ? tick : place, told: told), before: swapped.before, was: swapped.was)
        await reopen(session.piece)
        return true
    }

    /// The way back: the notes before are the main ones again. The file comes back as it was; with work done in the piece since, the
    /// notes change places once more instead, and the work follows them.
    func bringBack(from session: PolkaPieceSession) {
        guard !making, let made, made.file == session.piece.file else { return }
        making = true
        self.made = nil
        Task {
            defer { making = false }
            await rest(session)
            let id = session.piece.id
            let back = if PieceEdits.shared.isWorked(id) {
                await swap(id, to: made.was, made.file) != nil
            } else {
                (try? Data(made.before.utf8).write(to: made.file, options: .atomic)) != nil
            }
            guard back else {
                session.show(Self.notKept(session.text))
                return goOn(session)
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

    /// The piece stays on the screen as it was.
    private func goOn(_ session: PolkaPieceSession) {
        session.offers.asLeft.point.stays { [weak session] in session?.leavingNow() }
    }

    /// The notes `id` made the main ones of the open `piece` and its file written, with the file before, the main notes until now and the
    /// words of what followed the music; nil where music-core refused it.
    private func swap(_ piece: Int32, to id: String, _ file: URL) async -> (before: String, was: String, words: String)? {
        let sources = SourcesController(piece: piece, file: file)
        guard await sources.refresh(), let was = sources.layers.working, let notes = sources.layers.notes.first(where: { $0.id == id }) else { return nil }
        await sources.makeWorking(notes)
        guard let toast = SourcesHandover.toast(for: file), case .restore(let before) = toast.undo else { return nil }
        return (before, was, toast.text)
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
