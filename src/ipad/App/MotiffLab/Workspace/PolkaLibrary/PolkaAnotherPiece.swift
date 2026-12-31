import Combine
import Foundation

/// Another piece opened from a piece's screen, in its place: from the list under its title, or a place of a label. One that does not
/// open leaves the open one on the screen, which says so (`told`); one whose PDF is not on this iPad shows what it is and what to do
/// (PolkaPdfAwayScreen), and the open one is closed with its changes in its file.
@MainActor
final class PolkaAnotherPiece: ObservableObject {
    /// What did not open and why, for the piece's screen.
    @Published private(set) var told: PolkaSessionNotice?

    let library: LibraryModel
    let text: UIText

    init(library: LibraryModel) {
        self.library = library
        text = UIText.of(library.language)
    }

    /// The piece on the screen: the one whose PDF is not here, whose screen may stand over a piece that sounds, or the open one.
    var open: LibraryEntry? {
        let file = library.away?.url ?? library.piece?.file
        return library.entries.first { $0.url == file }
    }

    func open(_ entry: LibraryEntry) {
        guard entry.url != open?.url else { return }
        guard PolkaLibraryScreen.mayOpen(library.summaries[entry.url]) else { return tell(.noNotes(entry.title)) }
        PolkaSpeed.beginOpening()
        Task { await openFile(entry.url, entry.title) }
    }

    func openFile(_ file: URL, _ title: String) async {
        forget()
        let left = library.away
        library.showProblem(nil)
        await library.openProject(file)
        if library.piece?.file == file {
            library.away = nil
        } else if let what = PolkaLibraryNotice.What.unopened(title, in: library) {
            if library.away == nil { library.away = left }
            tell(what)
        } else if library.away?.url == file {
            await library.closeOpen()
        }
    }

    /// What was told is old: the same told again is news.
    func forget() {
        told = nil
    }

    /// What the list had to say after it closed.
    func say(_ words: String) {
        told = PolkaSessionNotice(text: words)
    }

    private func tell(_ what: PolkaLibraryNotice.What) {
        told = PolkaLibraryNotice(what, text).told
    }
}
