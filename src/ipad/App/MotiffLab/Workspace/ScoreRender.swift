import Foundation
import WebKit

/// The score's renders: one at a time, those asked meanwhile drawn once it is done (`RenderQueue`), which version of
/// the notes they draw (`engravings`), and what a render draws (`ScoreController.render`).
@MainActor
final class RenderQueue {
    /// The render under way, whether another is wanted after it, and whether one to come is wanted for more than a new
    /// layout for the screen («Ноты крупнее»).
    private var rendering: Task<Void, Never>?
    private var again = false
    private var whole = false
    /// How many times the notes began to be engraved again (`ScoreController.engraveScore`): the version of the notes
    /// a picture of their bars was drawn from (PolkaExcerptImages.Key).
    private(set) var engravings = 0

    /// Whether no render is under way.
    var idle: Bool { rendering == nil }

    /// The notes begin to be engraved again: what was drawn from them before is of an older version.
    func notesEngraved() {
        engravings += 1
    }

    /// Starts `render` now, or once the one under way is done; it is told whether it is wanted for more than a layout
    /// (`layoutOnly` for every request since the last).
    func schedule(layoutOnly: Bool, _ render: @escaping @MainActor (_ whole: Bool) async -> Void) {
        whole = whole || !layoutOnly
        guard rendering == nil else {
            again = true
            return
        }
        rendering = Task { [weak self] in
            guard let self else { return }
            let whole = self.whole
            self.whole = false
            await render(whole)
            self.rendering = nil
            if self.again {
                self.again = false
                self.schedule(layoutOnly: true, render)
            }
        }
    }
}

extension ScoreController {
    /// One render at a time; a piece, an appearance or a layout that changed meanwhile is drawn once it is done. One
    /// asked only for a new layout (`layoutOnly`) is skipped when that layout shows already.
    func scheduleRender(layoutOnly: Bool = false) {
        renders.schedule(layoutOnly: layoutOnly) { [weak self] whole in await self?.render(whole: whole) }
    }

    /// Draws the piece: its pages (the A4 pages or those laid out for the screen, `pagesToShow`), where they land, and
    /// every mark on them. With `whole` false (asked only for a layout), nothing when that layout shows already.
    func render(whole: Bool = true) async {
        guard let piece else { return }
        // The A4 pages, or those laid out for the screen at the piece's «Ноты крупнее» (ScoreLargerNotes.swift).
        let shownPages = await pagesToShow(piece)
        guard whole || shownPages.changed else { return }
        ProbeCounts.shared.add("renders")
        let timemap = (try? JSONSerialization.jsonObject(with: Data(shownPages.timemap.utf8))) ?? []
        do {
            // A page with nothing on it yet is told its view first, so its first pages are laid out once, as they will
            // show, not first as «Лентой»; one that shows pages knows it.
            if !shown { await sendPageViewNow() }
            let laid = try await scorePage.call(.show, ["pages": shownPages.pages, "timemap": timemap, "dark": dark, "screen": shownPages.screen]) as? [String: Any]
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
            await fingering.sendNow()
            await reading.sendNow()
            ProbeCounts.shared.mark("fingers")
            await sendInkHiddenNow()
            ProbeCounts.shared.mark("inkhidden")
            await sendClosedNow()
            ProbeCounts.shared.mark("closedsent")
            focusPage()
            // From the PDF's page in PDF | Notes (0023), as the piece first shows: the page of the notes where it starts; on a
            // new layout for «Ноты крупнее», the page that holds the place in view (E-score-17).
            if let tick = largerNotes.takeLanding(newLayout: shownPages.changed, firstRender: !rendered, opening: piece.landing?.tick) {
                await scorePage.send(.showTick, ["tick": tick, "instant": true])
            }
            if Landing.notesShowOnRender(piece.landing) { land() }
            await scorePage.send(.pen, penModel.penOn)
            applyInput()
            await sendModeNow()
            await sendPlayheadsNow()
            let marks = await MusicCore.run { PieceCore(piece: piece.id).send(.marks) }
            await marksModel.draw(marks)
            ProbeCounts.shared.mark("marks")
            await loadPhrases(piece)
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
            rendered = true
            ProbeCounts.shared.mark("rendered")
        } catch {
            land()
        }
    }
}
