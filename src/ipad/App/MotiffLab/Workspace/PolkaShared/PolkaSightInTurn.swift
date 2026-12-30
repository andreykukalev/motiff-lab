import Combine
import SwiftUI

/// Sight-reading through the stack (instruction of 30 December, part 11, «Игра с листа подряд»; canvas SP-05): past the last page of a
/// piece the next one of the stack opens at its first, back past the first page the one before at its last, the mode going on; past the
/// stack's ends nothing happens. The pieces with neither notes nor a PDF to read (`reads`), and those that did not open since
/// sight-reading began, are passed over. The one owner of the piece on its way (`arriving`), which its screen asks for as it comes
/// (PolkaSightArrival). Built by the library (PolkaOpenPieces), in the environment of every piece's screen.
@MainActor
@Observable
final class PolkaSightInTurn {
    /// Where the piece that comes is read from.
    enum End { case first, last }

    /// The piece asked for and where it is read from, until its pages stand there.
    private(set) var arriving: (file: URL, at: End)?

    private let library: LibraryModel
    private let rows: () -> [LibraryEntry]
    private let reads: (URL) -> Bool
    private let pageViews: PageViewModel
    private var unopened: Set<URL> = []
    @ObservationIgnored private var following: AnyCancellable?

    init(library: LibraryModel, rows: @escaping () -> [LibraryEntry], reads: @escaping (URL) -> Bool, pageViews: PageViewModel = .shared) {
        (self.library, self.rows, self.reads, self.pageViews) = (library, rows, reads, pageViews)
        // Read at sight another time, a piece is tried again.
        following = pageViews.$concert.dropFirst().filter { !$0 }.sink { [weak self] _ in self?.ended() }
    }

    /// The piece after the open one, for the words at the foot of its last page; nil where the open one is not of the stack or the last of it.
    var next: LibraryEntry? { neighbour(1) }

    /// The piece «Играть с листа» at the stack begins with: the open one, or the first; nil with none to read.
    var start: LibraryEntry? {
        let rows = rows().filter { reads($0.url) }
        return rows.first { $0.url == shown } ?? rows.first
    }

    /// «Играть с листа» at the stack: from the first page of `start`. `refused`: a piece did not open, and none after it.
    func begin(refused: @escaping (LibraryEntry) -> Void) {
        guard arriving == nil, !library.opening else { return }
        unopened = []
        guard let start else { return }
        // One whose file somebody else wrote meanwhile opens anew, as another does.
        guard start.url != shown || !library.isOpen(start.url) else {
            arriving = (start.url, .first)
            pageViews.choose(concert: true)
            // It may lie under the library.
            return library.held.again()
        }
        open(start, at: .first, by: 1) { refused(start) }
    }

    /// A turn past the last page (`by` 1) or the first (-1) of the open piece. Nothing where no piece is there.
    func go(_ by: Int) {
        guard pageViews.concert, arriving == nil, !library.opening, let entry = neighbour(by) else { return }
        open(entry, at: by > 0 ? .first : .last, by: by) {}
    }

    /// Where `piece` is read from as it comes; nil for one opened any other way, which stands as it was left.
    func end(of piece: OpenPiece) -> End? {
        arriving.flatMap { $0.file == piece.file ? $0.at : nil }
    }

    /// `piece` stands where it is read from.
    func stands(_ piece: OpenPiece) {
        if end(of: piece) != nil { arriving = nil }
    }

    /// The piece of `rows` that `reads`, next to the one of `file` on the way `by`; nil past the ends, and for a piece not among them.
    static func neighbour(of file: URL?, by: Int, in rows: [LibraryEntry], reads: (URL) -> Bool) -> LibraryEntry? {
        guard let at = rows.firstIndex(where: { $0.url == file }) else { return nil }
        return by > 0 ? rows[(at + 1)...].first { reads($0.url) } : rows[..<at].last { reads($0.url) }
    }

    /// The file of the piece on the screen; none while one whose PDF is not here stands over it.
    private var shown: URL? { library.away == nil ? library.piece?.file : nil }

    private func neighbour(_ by: Int, from file: URL? = nil) -> LibraryEntry? {
        Self.neighbour(of: file ?? shown, by: by, in: rows()) { reads($0) && !unopened.contains($0) }
    }

    /// `entry` opens, or the first past it that does; none: the piece on the screen stays, and `refused`.
    private func open(_ entry: LibraryEntry, at end: End, by: Int, refused: @escaping () -> Void) {
        // At once: another touch meanwhile asks for nothing.
        arriving = (entry.url, end)
        pageViews.nextAtSight = true
        Task {
            var entry: LibraryEntry? = entry
            while let file = entry?.url {
                arriving = (file, end)
                if await opens(file) || !pageViews.nextAtSight { break }
                unopened.insert(file)
                entry = neighbour(by, from: file)
            }
            // Left while the piece opened, it stands in the usual view.
            if entry != nil, pageViews.nextAtSight { pageViews.choose(concert: true) } else { arriving = nil }
            pageViews.nextAtSight = false
            if entry == nil { refused() }
        }
    }

    private func opens(_ file: URL) async -> Bool {
        PolkaSpeed.beginOpening()
        await library.openProject(file)
        // One that did not open is not told of: another does.
        library.away = nil
        library.showProblem(nil)
        return library.piece?.file == file
    }

    private func ended() {
        unopened = []
        arriving = nil
    }
}

private struct PolkaSightInTurnKey: EnvironmentKey {
    static let defaultValue: PolkaSightInTurn? = nil
}

extension EnvironmentValues {
    /// The stack read at sight; nil with no library behind the screen.
    var polkaSightInTurn: PolkaSightInTurn? {
        get { self[PolkaSightInTurnKey.self] }
        set { self[PolkaSightInTurnKey.self] = newValue }
    }
}
