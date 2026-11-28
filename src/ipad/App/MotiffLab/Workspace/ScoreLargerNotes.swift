import SwiftUI
import UIKit

/// «Ноты крупнее» on the Notes view (spec score-reading §4.3, ADR 0036 section 3, v1.7 e-6): the piece's step, which only
/// its project file keeps (`largerNotes`, `largerNotes.set`, project file 19), and the layout it gives. Above step 0 the
/// notes are laid out again by Verovio with the A4 page's options but a page of the room's shape for the screen's
/// orientation (`Engraver.larger`, `ScreenPage`). The same options always give the same layout (the lead's decision 2), so
/// one made is kept here, by the piece, the step and the orientation, and the layout never changes by itself (rule 3):
/// only the step, a turn of the iPad or new notes change it. Notes shown over the piece have no step of their own and
/// keep the A4 pages. The pencil's marks need nothing: each is kept against its bar (the lead's decision 1).
@MainActor
final class LargerNotesModel: ObservableObject {
    /// The piece's step as music-core last answered it; nil on notes only shown over the piece, and before it is read.
    @Published private(set) var answer: LargerNotesAnswer?
    /// The screen's shape as the screen last said it (a window wider than tall is landscape, as `PageViewSettings`); nil
    /// before it said.
    var landscape: Bool?
    /// The options of the layout shown (`Engraver.larger`); nil for the A4 pages.
    private(set) var shown: String?
    /// Which layout is shown, for the pages in view (`PagesInView.layout`): 0 for the A4 pages, else a number of its own
    /// for each layout for the screen shown, so the strip says «крупно» and the Contents' pages follow a new layout.
    private(set) var layout = 0
    /// Where the pages land after the layout that is being made, kept from the page in view as the layout changed.
    var landing: Double?
    /// The layouts made for the screen, by their options, the newest last; `kept` of them: a step in both orientations
    /// and the one before.
    private var made: [(options: String, engraving: Engraving)] = []
    private static let kept = 4
    private var layouts = 0
    /// The room for each orientation, kept once a layout for it was shown, while the app runs: the strips never change
    /// it, so the shelf lifted over a keyboard's bar never lays the notes out again (rule 3).
    private var rooms: [Bool: CGSize] = [:]
    /// The piece whose step was read.
    private var readPiece: Int32?
    /// The step last asked of music-core and not answered yet, so steps pressed quickly each count (E-score-18).
    private var asked: Int?

    /// Another piece in the controller: nothing of the last one's is kept.
    func open() {
        answer = nil
        readPiece = nil
        asked = nil
        made = []
        landing = nil
    }

    /// The notes changed (a correction, the tempo, even bars): each layout is made again when next shown.
    func forgetLayouts() {
        made = []
    }

    /// The piece's step, read once for it; none on notes only shown over the piece.
    func read(_ piece: OpenPiece) async {
        guard readPiece != piece.id else { return }
        readPiece = piece.id
        answer = piece.shownOnly ? nil : await PieceCore(piece: piece.id).largerNotes().value
    }

    /// A step more (1) or less (-1) than the one last asked, within the steps, set as music-core keeps it; false when it
    /// changed nothing or music-core refused.
    func step(by change: Int, on piece: Int32) async -> Bool {
        guard let answer else { return false }
        let from = asked ?? answer.step
        let next = min(max(from + change, 0), answer.maxStep)
        guard next != from else { return false }
        asked = next
        let set = await PieceCore(piece: piece).setLargerNotes(next).value
        if asked == next { asked = nil }
        guard let set else { return false }
        self.answer = set
        return true
    }

    /// The options of the layout wanted for a page of `page`'s size (`ScreenPage`); nil for the A4 pages: at step 0, on
    /// notes with no step, or before the screen's room is known.
    func options(page: CGSize?, evenBars: Bool) -> String? {
        guard let answer, answer.step > 0, let page else { return nil }
        return Engraver.larger(percent: answer.percent, page: page, evenBars: evenBars)
    }

    /// The layout for `options`, made once on the core's thread and kept.
    func engraving(_ options: String, of piece: OpenPiece) async -> Result<Engraving, EngraveError> {
        if let kept = made.first(where: { $0.options == options }) { return .success(kept.engraving) }
        let id = piece.id
        let title = piece.title
        let engraved = await MusicCore.run { Engraver.engrave(piece: id, title: title, options: options) }
        if case .success(let engraving) = engraved {
            made.removeAll { $0.options == options }
            made.append((options, engraving))
            if made.count > Self.kept { made.removeFirst() }
        }
        return engraved
    }

    /// The room for the orientation: the one kept, else as `measured` finds it now.
    func room(landscape: Bool, measured: () -> CGSize?) -> CGSize? {
        rooms[landscape] ?? measured()
    }

    /// The layout the page shows now: `options`, made for `room`, or nil for the A4 pages; a room a layout shows on is kept.
    func showing(_ options: String?, room: CGSize? = nil) {
        if options != nil, let room, let landscape { rooms[landscape] = room }
        guard options != shown else { return }
        shown = options
        if options != nil { layouts += 1 }
        layout = options == nil ? 0 : layouts
    }
}

/// The page «Ноты крупнее» lays the notes out on (spec §4.3: pages of the screen's shape for the orientation): the room
/// between the strips when the window fills the screen in that orientation, less the page's margins (score.css: `--s-4`
/// at the sides, `--pad-top` and `--pad-bottom` above and below), in whole points. From the screen, not the window, so
/// Split View and Stage Manager show the same layout smaller and never lay it out again (E-score-15).
enum ScreenPage {
    /// `screen`: the screen's size either way round; `chrome`: the height the strips and the safe area take from the window.
    static func size(screen: CGSize, landscape: Bool, chrome: CGFloat, margin: CGFloat) -> CGSize? {
        let long = max(screen.width, screen.height)
        let short = min(screen.width, screen.height)
        let width = (landscape ? long : short) - 2 * margin
        let height = (landscape ? short : long) - chrome - 2 * margin
        guard width > 0, height > 0 else { return nil }
        return CGSize(width: width.rounded(), height: height.rounded())
    }
}

/// ScoreController's part of «Ноты крупнее»: the step chosen, the screen's shape, and the pages each render shows.
extension ScoreController {
    /// The page of the screen's shape for the orientation the screen said: the one kept, else measured on the web view's
    /// window, where the strips and the safe area are what the window has beside the web view. Nil before the web view is
    /// in a window.
    private var screenPage: CGSize? {
        guard let landscape = largerNotes.landscape else { return nil }
        return largerNotes.room(landscape: landscape) { [webView] in
            guard let window = webView.window, let screen = window.windowScene?.screen.bounds.size else { return nil }
            // A web view not yet laid out for a turn of the iPad is larger than its window: no room is known until it is;
            // a measure taken meanwhile is put right by `pagesToShow`, which lays out what it measures after.
            let chrome = window.bounds.height - webView.bounds.height
            guard webView.bounds.height > 0, chrome >= 0, webView.bounds.width <= window.bounds.width else { return nil }
            return ScreenPage.size(screen: screen, landscape: landscape, chrome: chrome, margin: CGFloat.ds("s-4"))
        }
    }

    /// A step more (1) or less (-1) in «Вид страницы» (`largerNotes.set`): kept in the project, which is written with the
    /// piece as the screen goes or the app leaves (as the resume point), and the notes laid out for it. Not an undo step: a
    /// choice of how the piece shows, as the rest of «Вид страницы» (E-score-16).
    func chooseLargerNotes(by change: Int) {
        guard let piece else { return }
        Task {
            guard await largerNotes.step(by: change, on: piece.id) else { return }
            await layOutAgain()
        }
    }

    /// The screen's shape (a turn of the iPad, Split View): with the notes laid out for the screen, they are laid out for
    /// its new shape, each shape's layout made once.
    func screenShaped(landscape: Bool) {
        guard largerNotes.landscape != landscape else { return }
        largerNotes.landscape = landscape
        Task { await layOutAgain() }
    }

    /// The pages laid out again when the layout wanted is not the one shown, landing on the page that holds the first bar
    /// of the page in view, so the player keeps the place (E-score-17).
    private func layOutAgain() async {
        guard shown, let piece else { return }
        guard largerNotes.options(page: screenPage, evenBars: DeviceSettings.shared.isOn("score.evenBars")) != largerNotes.shown else { return }
        largerNotes.landing = await firstTick(onPage: pages.first)
        guard self.piece?.id == piece.id else { return }
        scheduleRender()
    }

    /// What a render shows: the layout for the screen at the piece's step, else the piece's A4 pages. It waits for a layout
    /// being made, and lays out the newest step and shape once that is done, so steps pressed quickly show only the last
    /// (E-score-18); one that cannot be made shows the A4 pages and says why.
    func pagesToShow(_ piece: OpenPiece) async -> (pages: [String], timemap: String, screen: Bool) {
        await largerNotes.read(piece)
        let even = DeviceSettings.shared.isOn("score.evenBars")
        var room = screenPage
        var wanted = largerNotes.options(page: room, evenBars: even)
        while let options = wanted {
            let made = await largerNotes.engraving(options, of: piece)
            room = screenPage
            wanted = largerNotes.options(page: room, evenBars: even)
            guard wanted == options else { continue }
            switch made {
            case .success(let engraving):
                largerNotes.showing(options, room: room)
                return (engraving.pages, engraving.timemap, true)
            case .failure(let error):
                showProblem(error.message)
                wanted = nil
            }
        }
        largerNotes.showing(nil)
        return (piece.pages, piece.timemap, false)
    }
}
