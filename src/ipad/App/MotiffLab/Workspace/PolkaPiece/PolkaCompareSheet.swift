import Foundation

/// Two places one under the other in a web view of its own (Web/compare.html over Scripts/score/compare-sheet.ts), as the draft's rows
/// are (PolkaDraftSheet): told what it shows, what sounds and whether the panels are away, it keeps that and tells it again when its page loads anew;
/// what the musician does on it comes back through `pressed`.
@MainActor
final class PolkaCompareSheet {
    var pressed: ((CompareEvent) -> Void)?
    let view = PolkaSheetPage("compare")
    private let page: ComparePage
    private var places: CompareShown?
    private var sounding = CompareSounding()
    private var away = false
    private var ready = false
    /// It shows `places`, so the rest can be told as it changes.
    private var shows = false

    init() {
        page = ComparePage(view.webView)
        view.loaded = { [weak self] in
            guard let self else { return }
            ready = true
            Task { await self.tell() }
        }
        view.lost = { [weak self] in self.map { ($0.ready, $0.shows) = (false, false) } }
        view.said = { [weak self] message in
            if let event = CompareEvent(message) { self?.pressed?(event) }
        }
    }

    func show(_ places: CompareShown) {
        guard places != self.places else { return }
        self.places = places
        if ready { Task { await tell() } }
    }

    func sound(_ sounding: CompareSounding) {
        self.sounding = sounding
        if shows { Task { await page.sound(sounding) } }
    }

    func bare(_ away: Bool) {
        self.away = away
        if shows { Task { await page.bare(away) } }
    }

    private func tell() async {
        guard let places else { return }
        do {
            try await page.show(places)
        } catch {
            return CompareEvent.broken("the compared places' page did not show them: \(error.localizedDescription)")
        }
        // Another came meanwhile: it has a call of its own.
        guard ready, places == self.places else { return }
        shows = true
        await page.sound(sounding)
        await page.bare(away)
    }
}
