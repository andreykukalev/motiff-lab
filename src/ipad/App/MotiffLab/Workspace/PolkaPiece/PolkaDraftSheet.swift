import Foundation
import QuartzCore

/// The draft's sheet in a web view of its own (Web/draft.html over Scripts/score/draft-sheet.ts), as the falling notes are
/// (RollController): the rows of notes Verovio engraved, one under another, moved to the side together. It is told what it
/// shows, which row is chosen and where the sound is, keeps that, and tells it again when its page loads, the first time or
/// after iPadOS ended its process; what the musician does on it comes back through `pressed`.
@MainActor
final class PolkaDraftSheet {
    /// What the page was told last.
    private struct Told {
        var sheet: DraftSheetShown?
        var chosen: (variant: String, beside: String?)?
        var position: RollPosition?
        var passage: (heard: PolkaDraftHeard, once: Bool)?
        var listening: RollPosition?
        var bare = false
    }

    var pressed: (@MainActor (DraftEvent) -> Void)?
    /// The page shows the rows it was told of, the first time and each time it loads anew.
    var stands: (@MainActor () -> Void)?
    let view = PolkaSheetPage("draft")
    private let page: DraftPage
    private var told = Told()
    private var ready = false
    /// It shows `told.sheet`, so the rest can be told as it changes.
    private var shows = false

    init() {
        page = DraftPage(view.webView)
        view.loaded = { [weak self] in self?.pageDidLoad() }
        view.lost = { [weak self] in self.map { ($0.ready, $0.shows) = (false, false) } }
        view.said = { [weak self] message in
            if let event = DraftEvent(message) { self?.pressed?(event) }
        }
    }

    func show(_ sheet: DraftSheetShown) {
        guard sheet != told.sheet else { return }
        told.sheet = sheet
        if ready { Task { await tell() } }
    }

    /// The row chosen and, while it is compared, the one `beside` it in turn.
    func choose(_ variant: String, beside: String?) {
        told.chosen = (variant, beside)
        if shows { Task { await page.choose(variant, beside: beside) } }
    }

    func position(_ tick: Double, playing: Bool) {
        let position = RollPosition(tick: tick, playing: playing, at: CACurrentMediaTime())
        told.position = position
        if shows { Task { await page.position(position) } }
    }

    /// What sounds, whose turn is when, round and round or `once`.
    func passage(_ heard: PolkaDraftHeard, once: Bool) {
        let now = heard == told.passage?.heard ? nil : RollPosition(tick: heard.from, playing: told.position?.playing ?? false, at: CACurrentMediaTime())
        told.passage = (heard, once)
        if let now { told.position = now }
        if shows { Task { await page.passage(end: heard.end, once: once, turns: heard.turns, now: now) } }
    }

    /// Where the sound of the recording beside is, in ms.
    func listen(_ moment: Int, playing: Bool) {
        let position = RollPosition(tick: Double(moment), playing: playing, at: CACurrentMediaTime())
        told.listening = position
        if shows { Task { await page.listen(position) } }
    }

    func bare(_ away: Bool) {
        guard away != told.bare else { return }
        told.bare = away
        if shows { Task { await page.bare(away) } }
    }

    /// The bars of the first row as the web view shows them now, each at its tick of the draft; none before it shows rows.
    func bars() async -> [PolkaPieceBarFrame] {
        shows ? await page.bars().compactMap(PolkaPieceBarFrame.init) : []
    }

    private func pageDidLoad() {
        ready = true
        Task { await tell() }
    }

    /// All it was told, to a page that shows nothing of it or another sheet.
    private func tell() async {
        guard let sheet = told.sheet else { return }
        do {
            try await page.show(sheet)
        } catch {
            return DraftEvent.broken("the draft's page did not show its rows: \(error.localizedDescription)")
        }
        // Another came meanwhile: it has a call of its own.
        guard ready, sheet == told.sheet else { return }
        shows = true
        if let chosen = told.chosen { await page.choose(chosen.variant, beside: chosen.beside) }
        if let passage = told.passage { await page.passage(end: passage.heard.end, once: passage.once, turns: passage.heard.turns, now: told.position) }
        if let listening = told.listening { await page.listen(listening) }
        await page.bare(told.bare)
        stands?()
    }
}
