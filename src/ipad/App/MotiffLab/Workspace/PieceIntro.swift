import Foundation

/// «Знакомство» (v1.15 «Путь фразы», the doors lane's part 3): one line in the hint strip on the first open of a piece with
/// notes and no work in it, what the piece is in numbers and where its work is, with the ways in. Whether the piece was
/// ever worked on is read from its project file as it opened (its marks, bookmarks and drafts, a guitar version); a piece
/// never worked on also has «Карта пьесы» filled on the shelf. Once shown it never comes back for that file on this iPad,
/// kept by the file's name in the device's settings, never in the project file or online (as `FirstHints`); it goes at
/// ✕, «Я её знаю» or the first selection. The one owner of that state, the workspace's; the line is `PieceIntroStrip`.
@MainActor
final class PieceIntro: ObservableObject {
    /// The project files whose line was shown, by name.
    static let doneKey = "motiff.pieceIntro.done"

    /// The piece had no work in it as it opened (E-doors-12).
    @Published private(set) var neverWorked = false
    /// The line stands in the hint strip (where the first hints leave it room).
    @Published private(set) var offered = false
    /// The piece's map was opened this visit.
    @Published private(set) var mapOpened = false
    private var file: String?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Whether a piece's summary says it holds work: marks (ink, margin notes, highlights, fingers), bookmarks, drafts or
    /// a guitar version.
    static func worked(_ summary: PieceSummary) -> Bool {
        summary.marks > 0 || summary.bookmarks > 0 || summary.drafts > 0 || summary.guitar
    }

    /// Reads the piece's file as it opened: whether it holds work, and so whether the line is offered, on a piece with notes
    /// (not a PDF, a recording or a view shown over the piece) whose line was never shown on this iPad and that opened with
    /// nothing selected, asked once the file is read, so a selection made meanwhile counts (E-doors-12). Changes
    /// `neverWorked` and `offered`.
    func read(_ piece: OpenPiece, selected: @autoclosure () -> Bool) async {
        guard !piece.isDocument, piece.recording == nil, !piece.shownOnly, piece.draft == nil, piece.own?.hasNotes ?? true,
              let url = piece.file else { return }
        let data = await Task.detached(priority: .utility) { try? Data(contentsOf: url) }.value
        guard let data, let summary = await PieceSummary.read(data, drafts: true) else { return }
        neverWorked = !Self.worked(summary)
        file = url.lastPathComponent
        offered = neverWorked && !selected() && !done.contains(url.lastPathComponent)
        #if DEBUG
        if ScreensHook.active && !ScreensHook.intro { offered = false }
        #endif
    }

    /// The line shown: it never comes back for this file on this iPad. Changes what is kept on this iPad.
    func keepShown() {
        guard let file, !done.contains(file) else { return }
        defaults.set(done.union([file]).sorted(), forKey: Self.doneKey)
    }

    /// Whether «Карта пьесы» is filled on the shelf: on a piece never worked on, until its map is opened this visit.
    var fillsMap: Bool { neverWorked && !mapOpened }

    /// The piece's map opened (`ScoreScreenContent.openDna`, not the map the Contents read for their memo): «Карта пьесы»
    /// is filled no more. Changes `mapOpened`.
    func openedMap() {
        if !mapOpened { mapOpened = true }
    }

    /// ✕, «Я её знаю» or the first selection: the line goes for this visit. Changes `offered`.
    func finish() {
        if offered { offered = false }
    }

    private var done: Set<String> {
        Set(defaults.stringArray(forKey: Self.doneKey) ?? [])
    }
}
