import Foundation

/// The notes of the labelled places of pieces that are not on the screen (brief 4.11.11; canvas T-03, T-05): for the
/// start of a place in the label's list and for a place beside another, the piece's file is read for its labelled
/// places with their bars and the phrases' names (`project.labels`) and opened in music-core beside the piece on the
/// screen, only to engrave bars from; each file once, as its first row shows, and closed again when the list goes
/// (`close`). music-core runs off the main thread; nothing here changes a file.
@MainActor
final class LabelNotes: ObservableObject {
    /// A piece read: its labelled places, and its number in music-core while its notes are open (nil for a piece
    /// whose notes do not open: its rows show no notes).
    struct Piece: Equatable, Sendable {
        var places = PieceLabelsAnswer()
        var open: Int32?
    }

    @Published private(set) var pieces: [URL: Piece] = [:]
    private var asked: Set<URL> = []
    private var closed = false
    private let language: String

    init(language: String) {
        self.language = language
    }

    /// The piece's labelled places and its notes are wanted; `pieces` has them once read. Each file is read once.
    func want(_ file: URL) {
        guard !closed, asked.insert(file).inserted else { return }
        let language = language
        Task { [weak self] in
            let places = await LabelCatalogue.places(in: file, language: language) ?? PieceLabelsAnswer()
            let open = await Self.open(file, language: language)
            guard let self, !self.closed else {
                if let open { _ = await MusicCore.run { MusicCore.close(piece: open) } }
                return
            }
            self.pieces[file] = Piece(places: places, open: open)
        }
    }

    /// The list went: every piece opened here is closed in music-core, and none is opened again.
    func close() {
        closed = true
        release()
    }

    private func release() {
        let open = pieces.values.compactMap(\.open)
        guard !open.isEmpty else { return }
        Task { _ = await MusicCore.run { open.map { MusicCore.close(piece: $0) } } }
    }

    /// The file's notes opened in music-core as a piece of their own; nil for a file that does not read or has no notes.
    nonisolated private static func open(_ file: URL, language: String) async -> Int32? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        let request = facadeRequest(OpenPiece.openRequest(language: language))
        let name = file.lastPathComponent
        return await MusicCore.run { () -> Int32? in
            guard let opened = facadeObject(MusicCore.open(fileName: name, data: data, request: request)),
                  let piece = (opened["piece"] as? NSNumber)?.int32Value, piece > 0 else { return nil }
            guard opened["document"] == nil, opened["recording"] == nil else {
                MusicCore.close(piece: piece)
                return nil
            }
            return piece
        }
    }
}
