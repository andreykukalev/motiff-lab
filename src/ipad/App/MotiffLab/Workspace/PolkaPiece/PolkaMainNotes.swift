import SwiftUI

/// «Сделать основными» (brief 4.13.4; canvas B-23): other notes of the open piece become its main ones, and it opens again on them in its
/// place, at the bar they were looked at. The musician's phrases, bookmarks and labels follow the music by its bars (VIEW-11), what else
/// was marked in the notes until now waits with them, and what was done is told with the way back (`bringBack`). The library's root
/// owns it, for the piece's screen goes meanwhile (`reopening`).
@MainActor
final class PolkaMainNotes: ObservableObject {
    private struct Made {
        let file: URL
        /// The piece's file as it was, and its main notes until then.
        let before: String
        let was: String
        /// What the piece had right after the change.
        let materials: Set<String>
    }

    /// Main notes are being changed now.
    @Published private(set) var making = false
    let reopening: PolkaPieceReopening
    private var made: Made?
    private var library: LibraryModel { reopening.library }

    init(reopening: PolkaPieceReopening) {
        self.reopening = reopening
    }

    /// `notes` made the main ones of the piece of `session`, which opens again at `tick` of them, nil for the bar the main notes are at now;
    /// false where they could not be, and all is as it was. What the file does not hold yet is written first, for the piece opens again
    /// from it; where the change could not be written, the piece opens as the file has it, and says so.
    func make(_ notes: SourceLayers.Notes, of session: PolkaPieceSession, at tick: Double? = nil) async -> Bool {
        let piece = session.piece
        guard !making, let file = piece.file else { return false }
        making = true
        defer { making = false }
        return await reopening.inTurn { [self] in await makeInTurn(notes, of: session, in: file, at: tick) }
    }

    private func makeInTurn(_ notes: SourceLayers.Notes, of session: PolkaPieceSession, in file: URL, at tick: Double?) async -> Bool {
        let piece = session.piece
        guard !reopening.isPast(piece) else { return false }
        reopening.notes = session
        let bar = session.player.barNumber(at: PolkaOtherNotes.seen(in: session))
        await reopening.rest(piece)
        let place = session.player.tick
        guard await reopening.isKept(piece), let swapped = await swap(piece, to: notes.id, file) else {
            reopening.goOn(piece)
            return false
        }
        made = Made(file: file, before: swapped.before, was: swapped.was, materials: swapped.materials)
        guard swapped.kept else {
            await reopen(piece, on: .again(at: place, told: Self.notKept(session.text)))
            return true
        }
        var at = tick
        if at == nil { at = await Self.start(of: bar, in: piece.id) }
        await reopen(piece, on: .again(at: at, told: Self.told(swapped.words)))
        return true
    }

    /// The way back: the notes before are the main ones again. The file comes back as it was; with work done in the piece since, or another
    /// source in it, the notes change places once more instead, and the work follows them.
    func bringBack(from session: PolkaPieceSession) {
        let piece = session.piece
        guard !making, let made, made.file == piece.file else { return }
        making = true
        Task {
            defer { making = false }
            _ = await reopening.inTurn { [self] in await bringBackInTurn(made, from: session) }
        }
    }

    private func bringBackInTurn(_ made: Made, from session: PolkaPieceSession) async -> Bool {
        let piece = session.piece
        guard !reopening.isPast(piece) else { return false }
        self.made = nil
        reopening.notes = session
        let place = session.player.tick
        await reopening.rest(piece)
        guard await reopening.isKept(piece), let back = await restore(made, piece) else {
            session.show(Self.notKept(session.text))
            reopening.goOn(piece)
            return false
        }
        if !back { self.made = made }
        await reopen(piece, on: back ? nil : .again(at: place, told: Self.notKept(session.text)))
        // Written once more as of now, so that the piece online takes it for the newer.
        if let piece = library.piece, piece.file == made.file { try? await ProjectFiles.save(piece: piece.id, to: made.file) }
        return back
    }

    // MARK: - The steps

    private func reopen(_ piece: OpenPiece, on landing: PolkaPieceLanding?) async {
        if await !reopening.reopen(piece, on: landing) { made = nil }
    }

    /// Where the bar `number` starts in the main notes of the open `piece`.
    private static func start(of number: Int?, in piece: Int32) async -> Double? {
        let bars = await PieceCore(piece: piece).playback().value.map { PlaybackScore($0).barNumbers } ?? []
        return PolkaOtherNotes.start(of: number, in: bars)
    }

    /// The notes before are the main ones in the file of the open `piece`, or it is as it was (false: the disk refused them); nil where
    /// music-core refused them. A piece whose file comes back is closed first, so that nothing of it is written over that file.
    private func restore(_ made: Made, _ piece: OpenPiece) async -> Bool? {
        let sources = SourcesController(piece: piece.id, file: made.file)
        guard await sources.refresh() else { return nil }
        if PieceEdits.shared.isWorked(piece.id) || Self.materials(sources.layers) != made.materials {
            return await swap(piece, to: made.was, made.file)?.kept
        }
        await ClosedPieces.close(piece.id)
        return (try? Data(made.before.utf8).write(to: made.file, options: .atomic)) != nil
    }

    /// What the piece has, each with its name and whether it is in the list of sources: what the musician can change of them in «Материалы пьесы».
    static func materials(_ layers: SourceLayers) -> Set<String> {
        Set(layers.originals.filter { !$0.isRemoved }.map { "\($0.id) \($0.hidden) \($0.shown)" } + layers.notes.map { "\($0.id) \($0.hidden) \($0.name ?? "")" })
    }

    /// The notes `id` made the main ones of the open `piece`, with the file before, the main notes until now, the words of what followed the
    /// music, what the piece has then and whether its file holds it; nil where music-core refused it.
    private func swap(_ piece: OpenPiece, to id: String, _ file: URL) async -> (before: String, was: String, words: String, materials: Set<String>, kept: Bool)? {
        let sources = SourcesController(piece: piece.id, file: file)
        guard await sources.refresh(), let was = sources.layers.working, let notes = sources.layers.notes.first(where: { $0.id == id }) else { return nil }
        await sources.makeWorking(notes)
        guard let toast = SourcesHandover.toast(for: file), case .restore(let before) = toast.undo else { return nil }
        await sources.refresh()
        return (before, was, toast.text, Self.materials(sources.layers), await reopening.isKept(piece))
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
