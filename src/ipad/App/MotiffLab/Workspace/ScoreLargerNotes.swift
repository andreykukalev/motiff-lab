import SwiftUI
import UIKit

/// «Ноты крупнее» on the Notes view (spec score-reading §4.3, ADR 0036 section 3, v1.7 e-6): the piece's step, which only
/// its project file keeps (`largerNotes`, `largerNotes.set`, project file 19), and the layout it gives. Above step 0 the
/// notes are laid out again by Verovio with the A4 page's options but a page of the room's shape for the screen's
/// orientation (`Engraver.larger`, `ScreenPage`). The same options always give the same layout (the lead's decision 2), so
/// one made is kept here, by the piece, the step and the orientation, and the layout never changes by itself (rule 3):
/// only the step, a turn of the iPad or new notes change it. Notes shown over the piece open on a screen of their own,
/// whose model has no step: they keep the A4 pages (lead decision 27). The pencil's marks need nothing: each is kept
/// against its bar (the lead's decision 1). The notes in another key (v1.10, `KeyViewModel`) are laid out the same way,
/// each layout kept by its options and semitones, and the suggested fingers shown (v1.10 fingering).
@MainActor
final class LargerNotesModel: ObservableObject {
    /// The piece's step as music-core last answered it; nil on notes only shown over the piece, and before it is read.
    @Published private(set) var answer: LargerNotesAnswer?
    /// The options of the layout shown (`Engraver.larger`); nil for the A4 pages. The one fact of whether the notes are
    /// laid out for the screen: the menu dims the sizes by it and the page is told one page whole by it (E-score-19).
    @Published private(set) var shown: String?
    /// Which layout is shown, for the pages in view (`PagesInView.layout`): 0 for the A4 pages, else a number of its own
    /// for each layout for the screen shown, so the strip says «крупно» and the Contents' pages follow a new layout.
    private(set) var layout = 0
    /// Where the pages land once a new layout shows, kept from the page in view as the layout changed (E-score-17).
    var landing: Double?
    /// The layouts made, by their options, semitones and the suggested fingers they show (`Self.made`), the newest last;
    /// `kept` of them: a step in both orientations and the one before. Those that could not be laid out are not tried
    /// again (`failed`, kept alike) until the notes change.
    private var made: [(key: String, engraving: Engraving)] = []
    private var failed: Set<String> = []
    /// How many times the layouts were forgotten: one made for notes that changed meanwhile is not kept.
    private var forgotten = 0
    /// The suggested fingers the pages shown carry (`showing`): a suggestion that shows the same needs no render.
    private(set) var shownFingers: [FingerPick] = []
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
    /// notes with no step, or before the screen's room is known.
    func options(page: CGSize?, evenBars: Bool) -> String? {
        guard let answer, answer.step > 0, let page else { return nil }
        return Engraver.larger(percent: answer.percent, page: page, evenBars: evenBars)
    }

    /// Whether `options` could not be laid out, for the notes `semitones` from the written ones with the suggested
    /// `fingers`, since the notes last changed.
    func hasFailed(_ options: String, semitones: Int = 0, fingers: [FingerPick] = []) -> Bool {
        failed.contains(Self.made(options, semitones, fingers: fingers))
    }

    /// The layout for `options` of the notes `semitones` from the written ones with a fingering suggestion's `fingers`
    /// (v1.10; the piece's own, `OpenPiece.fingers`, by default), made once on the core's thread and kept by all three, so
    /// a way shown again is not engraved again; a failure is kept too, by the same. Neither is kept when the layouts were
    /// forgotten meanwhile (the notes changed while it was made).
    func engraving(_ options: String, of piece: OpenPiece, semitones: Int = 0, fingers: [FingerPick]? = nil) async -> Result<Engraving, EngraveError> {
        let fingers = fingers ?? piece.fingers
        let key = Self.made(options, semitones, fingers: fingers)
        if let kept = made.first(where: { $0.key == key }) { return .success(kept.engraving) }
        let id = piece.id
        let title = piece.title
        let since = forgotten
        let engraved = await MusicCore.run { Engraver.engrave(piece: id, title: title, options: options, semitones: semitones, fingers: fingers) }
        guard forgotten == since else { return engraved }
        switch engraved {
        case .success(let engraving): keep(key, engraving)
        case .failure: failed.insert(key)
        }
        return engraved
    }

    /// What a layout is kept by: its options, the semitones where the notes are moved, and the suggested fingers it shows
    /// where there are any.
    static func made(_ options: String, _ semitones: Int, fingers: [FingerPick] = []) -> String {
        let moved = semitones == 0 ? options : "\(semitones) \(options)"
        return fingers.isEmpty ? moved : moved + " " + fingers.map { "\($0.noteId)=\($0.finger)" }.joined(separator: ",")
    }

    private func keep(_ key: String, _ engraving: Engraving) {
        made.removeAll { $0.key == key }
        made.append((key, engraving))
        if made.count > Self.kept { made.removeFirst() }
    }

    /// What a render shows: `engraving`, laid out with `options` for the screen, or the A4 pages for nil, of the notes
    /// `semitones` from the written ones, with the suggested `fingers` it carries (v1.10); `changed` when it is another
    /// layout or key than the one shown before.
    func showing(_ options: String?, _ engraving: Engraving, semitones: Int = 0, fingers: [FingerPick] = []) -> ShownPages {
        let changed = options != shown || semitones != shownSemitones
        shownSemitones = semitones
        shownFingers = fingers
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
            if let file = piece.file { try? await ProjectFiles.save(piece: piece.id, to: file) }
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

    /// The pages laid out again when the layout wanted is not the one shown, landing on the page that holds the first bar
    /// of the page in view, so the player keeps the place (E-score-17).
    private func layOutAgain() async {
        guard shown, let piece else { return }
        let wanted = largerNotes.options(page: screenPage, evenBars: DeviceSettings.shared.isOn("score.evenBars"))
        guard wanted != largerNotes.shown, !(wanted.map { largerNotes.hasFailed($0, semitones: keyModel.shown, fingers: fingersEngraved) } ?? false) else { return }
        largerNotes.landing = await firstTick(onPage: pages.first)
        guard self.piece?.id == piece.id else { return }
        scheduleRender(layoutOnly: true)
    }

    /// What a render shows: the layout for the screen at the piece's step, else the A4 pages.
    func pagesToShow(_ piece: OpenPiece) async -> ShownPages {
        await largerNotes.read(piece)
        let even = DeviceSettings.shared.isOn("score.evenBars")
        return await notesPages(piece, evenBars: even, semitones: keyModel.shown, fingers: fingersEngraved)
    }

    /// The piano's notes: the layout for the screen at the piece's step, else the A4 pages. It waits for a layout being
    /// made, and lays out the newest step and shape once that is done, so steps pressed quickly show only the last
    /// (E-score-18); one that cannot be made shows the A4 pages, once. In another key (`semitones`, v1.10) the
    /// notes moved, laid out alike; with a fingering suggestion's `fingers` (v1.10), each layout engraved with them.
    private func notesPages(_ piece: OpenPiece, evenBars even: Bool, semitones: Int, fingers: [FingerPick]) async -> ShownPages {
        var wanted = largerNotes.options(page: screenPage, evenBars: even)
        while let options = wanted, !largerNotes.hasFailed(options, semitones: semitones, fingers: fingers) {
            let made = await largerNotes.engraving(options, of: piece, semitones: semitones, fingers: fingers)
            wanted = largerNotes.options(page: screenPage, evenBars: even)
            guard wanted == options else { continue }
            switch made {
            case .success(let engraving): return largerNotes.showing(options, engraving, semitones: semitones, fingers: fingers)
            case .failure:
                wanted = nil
            }
        }
        return semitones == 0 ? await a4Pages(piece, evenBars: even, fingers: fingers) : await movedA4Pages(piece, evenBars: even, semitones: semitones, fingers: fingers)
    }

    /// The A4 pages of the notes in another key (v1.10), made and kept as a layout; one that cannot be made shows the
    /// written notes, once (E-key-8).
    private func movedA4Pages(_ piece: OpenPiece, evenBars: Bool, semitones: Int, fingers: [FingerPick]) async -> ShownPages {
        let options = Engraver.a4(evenBars: evenBars)
        if !largerNotes.hasFailed(options, semitones: semitones, fingers: fingers) {
            switch await largerNotes.engraving(options, of: piece, semitones: semitones, fingers: fingers) {
            case .success(let moved): return largerNotes.showing(nil, moved, semitones: semitones, fingers: fingers)
            case .failure: break
            }
        }
        return await a4Pages(piece, evenBars: evenBars, fingers: fingers)
    }

    /// The A4 pages: the piece's own where they carry the suggested `fingers` (`OpenPiece.fingers`), else made now (or
    /// kept) with them, as when it opened laid out for the screen (`OpenPiece.layout`); one that cannot be made shows the
    /// piece's own pages.
    private func a4Pages(_ piece: OpenPiece, evenBars: Bool, fingers: [FingerPick]) async -> ShownPages {
        let opened = Engraving(pages: piece.pages, timemap: piece.timemap)
        guard piece.layout != nil || piece.fingers != fingers else { return largerNotes.showing(nil, opened, fingers: fingers) }
        switch await largerNotes.engraving(Engraver.a4(evenBars: evenBars), of: piece, fingers: fingers) {
        case .success(let a4): return largerNotes.showing(nil, a4, fingers: fingers)
        case .failure: return largerNotes.showing(piece.layout, opened, fingers: piece.fingers)
        }
    }
}
