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
    /// The piece's screen has gone: notes still on their way are not for it.
    private var gone = false
    /// They are being made the main ones.
    private var becoming = false

    /// The piece's main notes can be changed: it is not only to be read.
    var mayBecomeMain: Bool { main?.piece.own?.readOnly != true }

    /// The piece's own session, and the way for its materials to open the others. Once, as the screen appears.
    func wire(_ main: PolkaPieceSession, _ materials: PolkaPieceMaterials) {
        self.main = main
        gone = false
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
        // From others to others the main notes, which the bar went to, have not drawn it yet.
        let bar = shown == nil ? main.player.barNumber(at: Self.seen(in: main)) : met
        let sources = SourcesController(piece: main.piece.id)
        guard var piece = await sources.openNotes(notes, title: main.piece.title, at: nil) else {
            main.show(PolkaSessionNotice(text: main.text["polkaPiece.others.notOpened"]))
            return false
        }
        let bars = await PieceCore(piece: piece.id).playback().value.map { PlaybackScore($0).barNumbers } ?? []
        guard !gone else {
            close(piece.id)
            return false
        }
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

    /// The piece's screen goes, and the others with it.
    func screenGone() {
        gone = true
        forget()
    }

    /// «Сделать основными»: these are the piece's main notes from here on, at the bar they are looked at; said on their screen where they
    /// could not be.
    func becomeMain(by mainNotes: PolkaMainNotes) async {
        guard let main, let shown, !becoming else { return }
        becoming = true
        defer { becoming = false }
        shown.session.stopSound()
        await leave()
        guard await !mainNotes.make(shown.notes, of: main, at: Self.seen(in: shown.session)) else { return }
        shown.session.show(PolkaSessionNotice(text: main.text["polkaPiece.others.notMade"]))
    }

    /// Changes `shown`, and closes the notes there were: their number is only of this screen.
    private func show(_ now: Shown?) {
        let before = shown?.session.piece.id
        shown = now
        if let before { close(before) }
    }

    private func close(_ piece: Int32) {
        Task { _ = await MusicCore.run { MusicCore.close(piece: piece) } }
    }
}

extension PolkaPieceSession {
    /// What a control of the main notes alone says over others, and a touch of it that says so; nil in the main notes.
    var onlyInMain: PolkaAction? {
        guard piece.shownOnly else { return nil }
        let words = text["polkaPiece.others.only"]
        return PolkaAction(title: words) { [weak self] in self?.show(PolkaSessionNotice(text: words)) }
    }
}
