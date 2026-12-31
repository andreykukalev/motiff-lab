import Combine
import Foundation
import WebKit

/// The score's renders: one at a time, those asked meanwhile drawn once it is done (`RenderQueue`), which version of
/// the notes they draw (`engravings`), and what a render draws (`ScoreController.render`).
@MainActor
final class RenderQueue {
    /// The render under way, and whether another is wanted after it.
    private var rendering: Task<Void, Never>?
    private var again = false
    /// How many times the notes began to be engraved again (`ScoreController.engraveScore`): the version of the notes
    /// a picture of their bars was drawn from (PolkaExcerptImages.Key).
    private(set) var engravings = 0
    /// How many times pages were drawn: which of them what the page tells is about (`ScoreController.PagesInView`).
    private(set) var drawn = 0

    /// The page is told what stands in the notes it drew: a tool that keeps something there tells it again.
    let tells = PassthroughSubject<Void, Never>()

    /// Whether no render is under way.
    var idle: Bool { rendering == nil }

    /// The notes begin to be engraved again: what was drawn from them before is of an older version.
    func notesEngraved() {
        engravings += 1
    }

    /// Pages are drawn in the place of those before.
    func draws() {
        drawn += 1
    }

    /// Starts `render` now, or once the one under way is done.
    func schedule(_ render: @escaping @MainActor () async -> Void) {
        guard rendering == nil else {
            again = true
            return
        }
        rendering = Task { [weak self] in
            await render()
            guard let self else { return }
            self.rendering = nil
            if self.again {
                self.again = false
                self.schedule(render)
            }
        }
    }
}

extension ScoreController {
    /// One render at a time; a piece, an appearance or a key that changed meanwhile is drawn once it is done.
    func scheduleRender() {
        renders.schedule { [weak self] in await self?.render() }
    }

    /// The pages a render shows: the piece's own, or in another key those of the notes moved, the written ones where they
    /// cannot be laid out.
    private func pagesToShow(_ piece: OpenPiece) async -> (pages: [String], timemap: String) {
        let semitones = keyModel.shown
        if semitones != 0, let moved = await keyModel.pages.engraving(of: piece, semitones: semitones) { return (moved.pages, moved.timemap) }
        return (piece.pages, piece.timemap)
    }

    /// Draws the piece: its pages (`pagesToShow`), where they land, and every mark on them. The pages of a piece drawn already
    /// are seen until then, and go to where they stand now (ipad-page/page-lines-motion.ts), back at `view` where the line
    /// worked on was not in it.
    func render(at view: ViewKept? = nil) async {
        guard let piece else { return }
        let shownPages = await pagesToShow(piece)
        ProbeCounts.shared.add("renders")
        let timemap = (try? JSONSerialization.jsonObject(with: Data(shownPages.timemap.utf8))) ?? []
        do {
            // A page with nothing on it yet is told its view first, so its first pages are laid out once, as they will
            // show, not first as «Лентой»; one that shows pages knows it.
            if !shown { await sendPageViewNow() }
            renders.draws()
            let laid = try await scorePage.call(.show, ["pages": shownPages.pages, "timemap": timemap, "moves": rendered]) as? [String: Any]
            if let space = (laid?["space"] as? NSNumber)?.doubleValue, space > 0 {
                staffSpace = space
            }
            // Published: said only when it changes, so a render of pages already drawn redraws no view for it.
            if !shown { shown = true }
            ProbeCounts.shared.mark("drawn")
            #if DEBUG
            // When WebKit has painted the pages shown (the frame after them, for the speed test's phases), beside the sends.
            let webView = webView
            Task {
                _ = try? await webView.callAsyncJavaScript("await new Promise(done => requestAnimationFrame(() => setTimeout(done))); return 0", contentWorld: .page)
                ProbeCounts.shared.mark("painted")
            }
            #endif
            // The pages brought to the view «Вид страницы» says before the notes land on their page.
            await sendPageViewNow()
            ProbeCounts.shared.mark("pageview")
            await sendConcertNow()
            ProbeCounts.shared.mark("concert")
            await fingering.rendered()
            await reading.rendered()
            renders.tells.send()
            ProbeCounts.shared.mark("fingers")
            await sendInkHiddenNow()
            ProbeCounts.shared.mark("inkhidden")
            await sendClosedNow()
            ProbeCounts.shared.mark("closedsent")
            focusPage()
            // From the PDF's page in PDF | Notes (0023), as the piece first shows: the page of the notes where it starts.
            if !rendered, let tick = piece.landing?.tick {
                await scorePage.send(.showTick, ["tick": tick, "instant": true])
            }
            await rest.standsAsLeft()
            if Landing.notesShowOnRender(piece.landing) { land() }
            stylus.look()
            applyInput()
            await sendModeNow()
            await sendPlayheadsNow()
            let marks = await MusicCore.run { PieceCore(piece: piece.id).send(.marks) }
            await marksModel.draw(marks)
            ProbeCounts.shared.mark("marks")
            // The phrases are of the main notes: other notes shown over them have none.
            if !piece.shownOnly || piece.draft != nil { await loadPhrases(piece) }
            await labelSigns.draw()
            await marksModel.drawBookmarks()
            await checkModel.load(in: piece.id)
            await marksModel.loadSettings(of: piece.id)
            await marksModel.applyLayers()
            await draftModel.load(piece.draft, on: piece.id)
            await seamsModel.load(piece.draft, on: piece.id)
            anchorsModel.keep(piece.draft)
            await sourcesModel.loadVersions(of: piece.id)
            if !ringed.isEmpty { await showRings(scroll: false) }
            await applyBeats()
            let moved = try? await scorePage.call(.arriveLines, view?.place?.page ?? [:]) as? Bool
            rendered = true
            if moved != true, let view { await showPlace(view.place, zoom: view.zoom, left: view.left) }
            rest.drawn()
            ProbeCounts.shared.mark("rendered")
        } catch {
            rest.clear()
            land()
        }
    }
}
