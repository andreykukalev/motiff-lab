import Foundation

/// The notes of a source that are not the piece's main ones, over them on the screen (brief 4.2.1 and part 9 of 29.12; canvas B-23): opened
/// to be looked at and listened to, in a session of their own that keeps nothing in the piece, whose phrases, bookmarks, fingers and
/// pencil are in the main notes. Both ways the same bar stays on the screen, by its number. The screen of the piece owns this;
/// PolkaOtherNotesScreen shows it, and «Сделать основными» there is PolkaMainNotes'.
@MainActor
final class PolkaOtherNotes: ObservableObject, PolkaOtherNotesOpening {
    struct Shown {
        let session: PolkaPieceSession
        let notes: SourceLayers.Notes
    }

    /// The notes on the screen, or on their way to it.
    @Published private(set) var shown: Shown?
    /// The bar the main notes and these last met at.
    private var met: Int?
    private weak var main: PolkaPieceSession?

    /// The piece's own session, and the way for its materials to open the others. Once, as the screen appears.
    func wire(_ main: PolkaPieceSession, _ materials: PolkaPieceMaterials) {
        self.main = main
        materials.otherNotes = self
    }

    /// Where a session's notes are looked at: at the sound's cursor while it is in view, else from the first line in view.
    static func seen(in session: PolkaPieceSession) -> Double {
        let (tick, lines) = (session.player.tick, session.score.drawnPlaces.sheet.shown?.lines)
        guard let lines, !lines.contains(tick) else { return tick }
        return lines.lowerBound
    }

    /// Where the bar printed `number` starts; the last bar before it where there is none of that number.
    nonisolated static func start(of number: Int?, in bars: [(start: Double, number: Int)]) -> Double? {
        guard let number else { return nil }
        return (bars.first { $0.number == number } ?? bars.last { $0.number <= number } ?? bars.first)?.start
    }

    func open(_ source: PolkaPieceSource) async -> Bool {
        guard let main, let notes = source.others else { return false }
        let bar = main.player.barNumber(at: Self.seen(in: main))
        let sources = SourcesController(piece: main.piece.id)
        guard var piece = await sources.openNotes(notes, title: main.piece.title, at: nil) else {
            main.show(PolkaSessionNotice(text: main.text["polkaPiece.others.notOpened"]))
            return false
        }
        let bars = await PieceCore(piece: piece.id).playback().value.map { PlaybackScore($0).barNumbers } ?? []
        piece.landing = Self.start(of: bar, in: bars).map { .tick($0) }
        met = bar
        show(Shown(session: PolkaPieceSession(piece: piece), notes: notes))
        return true
    }

    func leave() async {
        guard let main, let shown, let bar = shown.session.player.barNumber(at: Self.seen(in: shown.session)), bar != met,
              let tick = Self.start(of: bar, in: main.player.barNumbers) else { return }
        met = bar
        if main.score.selectionModel.selection == nil { main.player.apply(.place(tick)) }
        await main.score.reveal(tick)
    }

    func forget() {
        show(nil)
    }

    /// «Сделать основными»: these are the piece's main notes from here on, at the bar they are looked at; said on their screen where they
    /// could not be.
    func becomeMain(by mainNotes: PolkaMainNotes) async {
        guard let main, let shown else { return }
        shown.session.stopSound()
        await leave()
        guard await !mainNotes.make(shown.notes, of: main, at: Self.seen(in: shown.session)) else { return }
        shown.session.show(PolkaSessionNotice(text: main.text["polkaPiece.others.notMade"]))
    }

    /// Changes `shown`, and closes the notes there were: their number is only of this screen.
    private func show(_ now: Shown?) {
        let gone = shown?.session.piece.id
        shown = now
        if let gone { Task { _ = await MusicCore.run { MusicCore.close(piece: gone) } } }
    }
}
