import SwiftUI
import UIKit

/// «Ноты крупнее» on the Notes view (spec score-reading §4.3, ADR 0036 section 3, v1.7 e-6): the piece's step, which only
/// its project file keeps (`largerNotes`, `largerNotes.set`, project file 19), and the layout it gives. Above step 0 the
/// notes are laid out again by Verovio with the A4 page's options but a page of the room's shape for the screen's
/// orientation (`Engraver.larger`, `ScreenPage`). The same options always give the same layout (the lead's decision 2), so
/// one made is kept here, by the piece, the step and the orientation, and the layout never changes by itself (rule 3):
/// only the step, a turn of the iPad, another «Вид страницы» or new notes change it. Notes shown over the piece open on a
/// screen of their own, whose model has no step: they keep the A4 pages, the piece's own lines (`PieceLayout`; lead
/// decision 27). The pencil's marks need
/// nothing: each is kept against its bar (the lead's decision 1). The notes in another key (v1.10, `KeyViewModel`) are laid out the same way,
/// each layout kept by its options and semitones.
@MainActor
final class LargerNotesModel: ObservableObject {
    /// The piece's step as music-core last answered it; nil on notes only shown over the piece, and before it is read.
    @Published private(set) var answer: LargerNotesAnswer?
    /// The options of the layout shown (`Engraver.larger`); nil for the A4 pages. The one fact of whether the notes are
    /// laid out for the screen: the menu dims the sizes by it and the page is told one page to a view by it (E-score-19).
    @Published private(set) var shown: String?
    /// Which layout is shown, for the pages in view (`PagesInView.layout`): 0 for the A4 pages, else a number of its own
    /// for each layout for the screen shown, so the strip says «крупно» and the Contents' pages follow a new layout.
    private(set) var layout = 0
    /// Where the pages land once a new layout shows, kept from the page in view as the layout changed (E-score-17).
    var landing: Double?
    /// The layouts made, by their options and semitones (`Self.made`), the newest last;
    /// `kept` of them: a step in both orientations and the one before. Those that could not be laid out are not tried
    /// again (`failed`, kept alike) until the notes change.
    private var made: [(key: String, engraving: Engraving)] = []
    private var failed: Set<String> = []
    /// How many times the layouts were forgotten: one made for notes that changed meanwhile is not kept.
    private var forgotten = 0
    private static let kept = 4
    private var layouts = 0
    /// The piece whose step was read.
    private var readPiece: Int32?
    /// The semitones of the notes shown, 0 as written: a render in another key is another layout (`showing`).
    private var shownSemitones = 0
    /// The step last asked of music-core and not answered yet, so steps pressed quickly each count (E-score-18).
    private var asked: Int?
    /// How many steps were asked, and which of them `answer` is the answer to: the answers come back each in a task of
    /// its own, in no promised order, and one to an earlier step never replaces a later step's (`took`).
    private var asks = 0
    private var answeredAsk = 0

    /// Another piece in the controller: nothing of the last one's is kept.
    func open() {
        answer = nil
        readPiece = nil
        asked = nil
        landing = nil
        shown = nil
        shownSemitones = 0
        layout = 0
        forgetLayouts()
    }

    /// The notes changed (a correction, the tempo, even bars): each layout is made again when next shown.
    func forgetLayouts() {
        made = []
        failed = []
        forgotten += 1
    }

    /// The piece's step, read once for it, and the pages it opened laid out for the screen with, if it did
    /// (`OpenPiece.layout`); none on notes only shown over the piece.
    func read(_ piece: OpenPiece) async {
        guard readPiece != piece.id else { return }
        readPiece = piece.id
        if let options = piece.layout { keep(options, Engraving(pages: piece.pages, timemap: piece.timemap)) }
        answer = piece.shownOnly ? nil : await PieceCore(piece: piece.id).largerNotes().value
    }

    /// A step more (1) or less (-1) than the one last asked, within the steps, set as music-core keeps it; false when it
    /// changed nothing or music-core refused.
    func step(by change: Int, on piece: Int32) async -> Bool {
        guard let ask = beginAsk(by: change) else { return false }
        return took(await PieceCore(piece: piece).setLargerNotes(ask.step).value, for: ask)
    }

    /// A step asked of music-core: which, and its number among the steps asked.
    struct Ask {
        let step: Int
        let number: Int
    }

    /// The step `change` from the one last asked, within the steps, noted as asked (`asked`); nil when that is no other
    /// step or no step was read.
    func beginAsk(by change: Int) -> Ask? {
        guard let answer else { return nil }
        let from = asked ?? answer.step
        let next = min(max(from + change, 0), answer.maxStep)
        guard next != from else { return nil }
        asked = next
        asks += 1
        return Ask(step: next, number: asks)
    }

    /// Music-core's answer to `ask`, nil for a refusal: it becomes `answer` unless a later step's answer already has,
    /// since music-core takes the steps in the order asked and the last one's answer is what the project keeps. False
    /// for a refusal.
    func took(_ set: LargerNotesAnswer?, for ask: Ask) -> Bool {
        if asked == ask.step { asked = nil }
        guard let set else { return false }
        if ask.number > answeredAsk {
            answeredAsk = ask.number
            answer = set
        }
        return true
    }

    /// The options of the layout wanted for a page of `page`'s size (`ScreenPage`); nil for the A4 pages: at step 0, on
    /// notes with no step, or before the screen's room is known. The per cent is of the A4 page as «Вид страницы» shows it.
    func options(page: CGSize?, evenBars: Bool) -> String? {
        guard let answer, answer.step > 0, let page else { return nil }
        return Engraver.larger(percent: answer.percent, on: PageViewModel.shared.settings.largerPage(in: page), evenBars: evenBars)
    }

    /// Whether `options` could not be laid out, for the notes `semitones` from the written ones, since the notes last
    /// changed.
    func hasFailed(_ options: String, semitones: Int = 0) -> Bool {
        failed.contains(Self.made(options, semitones))
    }

    /// The layout for `options` of the notes `semitones` from the written ones (`made`).
    func engraving(_ options: String, of piece: OpenPiece, semitones: Int = 0) async -> Result<Engraving, EngraveError> {
        await layOut(options, semitones, of: piece) { Engraver.engrave(piece: $0, title: $1, options: options, semitones: semitones) }
    }

    /// The layout on the piece's own lines (`PieceLayout`), kept as `lines` names it.
    func onLines(evenBars: Bool, of piece: OpenPiece, semitones: Int = 0) async -> Result<Engraving, EngraveError> {
        await layOut(Self.lines(evenBars: evenBars), semitones, of: piece) { Engraver.engrave(piece: $0, title: $1, evenBars: evenBars, semitones: semitones) }
    }

    /// What stands for a layout's options where the notes are on their own lines (`engraving`, `hasFailed`).
    static func lines(evenBars: Bool) -> String { evenBars ? "lines, even" : "lines, dense" }

    /// The layout `make` engraves for `options` and `semitones`, made once on the core's thread and kept by both; a failure
    /// is kept too, by the same. Neither is kept when the layouts were forgotten meanwhile (the notes changed while it was
    /// made).
    private func layOut(
        _ options: String, _ semitones: Int, of piece: OpenPiece, by make: @escaping @Sendable (Int32, String) -> Result<Engraving, EngraveError>
    ) async -> Result<Engraving, EngraveError> {
        let key = Self.made(options, semitones)
        if let kept = made.first(where: { $0.key == key }) { return .success(kept.engraving) }
        let id = piece.id
        let title = piece.title
        let since = forgotten
        let engraved = await MusicCore.run { make(id, title) }
        guard forgotten == since else { return engraved }
        switch engraved {
        case .success(let engraving): keep(key, engraving)
        case .failure: failed.insert(key)
        }
        return engraved
    }

    /// What a layout is kept by: its options, and the semitones where the notes are moved.
    static func made(_ options: String, _ semitones: Int) -> String {
        semitones == 0 ? options : "\(semitones) \(options)"
    }

    private func keep(_ key: String, _ engraving: Engraving) {
        made.removeAll { $0.key == key }
        made.append((key, engraving))
        if made.count > Self.kept { made.removeFirst() }
    }

    /// What a render shows: `engraving`, laid out with `options` for the screen, or the A4 pages for nil, of the notes
    /// `semitones` from the written ones; `changed` when it is another layout or key than the one shown before.
    func showing(_ options: String?, _ engraving: Engraving, semitones: Int = 0) -> ShownPages {
        let changed = options != shown || semitones != shownSemitones
        shownSemitones = semitones
        if options != shown {
            shown = options
            if options != nil { layouts += 1 }
            layout = options == nil ? 0 : layouts
        }
        return ShownPages(pages: engraving.pages, timemap: engraving.timemap, screen: options != nil, changed: changed)
    }

    /// Where a render lands (E-score-17): on a new layout, the place kept as it changed, used up then; else, on the piece's
    /// first render only, where it opens (`opening`, the PDF's page in PDF | Notes); else nowhere, so a render that shows
    /// the same layout again (the second of two coalesced, a new appearance) keeps the page where the player is.
    func takeLanding(newLayout: Bool, firstRender: Bool, opening: Double?) -> Double? {
        if newLayout, let kept = landing {
            landing = nil
            return kept
        }
        return firstRender ? opening : nil
    }
}

/// The pages a render shows (`ScoreController.pagesToShow`): the A4 pages or a layout for the screen (`screen`), and
/// whether that is another layout than the one shown before (`changed`).
struct ShownPages {
    let pages: [String]
    let timemap: String
    let screen: Bool
    let changed: Bool
}

/// ScoreController's part of «Ноты крупнее»: the step chosen, the screen's shape, and the pages each render shows.
extension ScoreController {
    /// The page for the screen now (`ScreenPage`), from the web view's scene, else the app's.
    private var screenPage: CGSize? { ScreenPage.page(in: webView.window) }

    /// A step more (1) or less (-1) in «Вид страницы» (`largerNotes.set`): kept in the project and written to its file at
    /// once, as the piece's tempo is, and the notes laid out for it. Not an undo step: a choice of how the piece shows, as
    /// the rest of «Вид страницы» (E-score-16).
    func chooseLargerNotes(by change: Int) {
        guard let piece else { return }
        Task {
            guard await largerNotes.step(by: change, on: piece.id) else { return }
            await layOutAgain()
        }
    }

    /// The room between the strips changed size (a turn of the iPad, Split View, the shelf over a keyboard's bar, the
    /// screen as it first lays out): the notes are laid out again only when the page for the screen is another, which is
    /// the scene's orientation's alone (E-score-15); a render that found no room yet is made once it is known. Keeps the
    /// screen's safe area from the web view's window first (`ScreenPage.keepSafeArea`).
    func screenShaped() {
        ScreenPage.keepSafeArea(from: webView.window)
        Task { await layOutAgain() }
    }

    /// The pages laid out again when the layout wanted is not the one shown (another step, room or «Вид страницы»), landing
    /// on the page that holds the first bar of the page in view, so the player keeps the place (E-score-17).
    func layOutAgain() async {
        guard shown, let piece else { return }
        let wanted = largerNotes.options(page: screenPage, evenBars: DeviceSettings.shared.isOn("score.evenBars"))
        guard wanted != largerNotes.shown, !(wanted.map { largerNotes.hasFailed($0, semitones: keyModel.shown) } ?? false) else { return }
        largerNotes.landing = await firstTick(onPage: pages.first)
        guard self.piece?.id == piece.id else { return }
        scheduleRender(layoutOnly: true)
    }

    /// What a render shows: the layout for the screen at the piece's step, else the A4 pages.
    func pagesToShow(_ piece: OpenPiece) async -> ShownPages {
        await largerNotes.read(piece)
        let even = DeviceSettings.shared.isOn("score.evenBars")
        return await notesPages(piece, evenBars: even, semitones: keyModel.shown)
    }

    /// The piano's notes: the layout for the screen at the piece's step, else the A4 pages. It waits for a layout being
    /// made, and lays out the newest step and shape once that is done, so steps pressed quickly show only the last
    /// (E-score-18); one that cannot be made shows the A4 pages, once. In another key (`semitones`, v1.10) the
    /// notes moved, laid out alike.
    private func notesPages(_ piece: OpenPiece, evenBars even: Bool, semitones: Int) async -> ShownPages {
        var wanted = largerNotes.options(page: screenPage, evenBars: even)
        while let options = wanted, !largerNotes.hasFailed(options, semitones: semitones) {
            let made = await largerNotes.engraving(options, of: piece, semitones: semitones)
            wanted = largerNotes.options(page: screenPage, evenBars: even)
            guard wanted == options else { continue }
            switch made {
            case .success(let engraving): return largerNotes.showing(options, engraving, semitones: semitones)
            case .failure:
                wanted = nil
            }
        }
        return semitones == 0 ? await a4Pages(piece, evenBars: even) : await movedA4Pages(piece, evenBars: even, semitones: semitones)
    }

    /// The A4 pages of the notes in another key (v1.10), on the same lines, made and kept as a layout; one that cannot be made shows the
    /// written notes, once (E-key-8).
    private func movedA4Pages(_ piece: OpenPiece, evenBars: Bool, semitones: Int) async -> ShownPages {
        if !largerNotes.hasFailed(LargerNotesModel.lines(evenBars: evenBars), semitones: semitones) {
            switch await largerNotes.onLines(evenBars: evenBars, of: piece, semitones: semitones) {
            case .success(let moved): return largerNotes.showing(nil, moved, semitones: semitones)
            case .failure: break
            }
        }
        return await a4Pages(piece, evenBars: evenBars)
    }

    /// The A4 pages: the piece's own, else made now (or kept) when it opened laid out for the screen
    /// (`OpenPiece.layout`); one that cannot be made shows the piece's own pages.
    private func a4Pages(_ piece: OpenPiece, evenBars: Bool) async -> ShownPages {
        let opened = Engraving(pages: piece.pages, timemap: piece.timemap)
        guard piece.layout != nil else { return largerNotes.showing(nil, opened) }
        switch await largerNotes.onLines(evenBars: evenBars, of: piece) {
        case .success(let a4): return largerNotes.showing(nil, a4)
        case .failure: return largerNotes.showing(piece.layout, opened)
        }
    }
}
