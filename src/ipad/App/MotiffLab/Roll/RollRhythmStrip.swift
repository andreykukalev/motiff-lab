import Combine

/// The rhythm of two hands as one strip in the roll's place (2.0 stage 3, brief 4.4.13: music-core's `rhythm.hands`,
/// with the strip's words: "right", "left" and "aria"), or the roll again. It owns what the strip shows and tells the
/// roll's page (`RollPage.rhythm`): at once while the page is loaded, and again on each load (the roll's first, a page
/// loaded again after its process ended), so the strip stays.
@MainActor
final class RollRhythmStrip {
    private let roll: RollController
    /// The rhythm shown; nil while the roll itself shows.
    private var shown: (hands: RhythmHandsAnswer, labels: [String: String])?
    /// Whether the roll's page is loaded, as the roll last said.
    private var pageLoaded = false
    private var following: AnyCancellable?

    init(roll: RollController) {
        self.roll = roll
        following = roll.$loaded.removeDuplicates().sink { [weak self] loaded in self?.pageLoadedChanged(loaded) }
    }

    /// Shows the rhythm with its words, or the roll again (nil). Starts telling the page when it is loaded.
    func show(_ hands: RhythmHandsAnswer?, labels: [String: String] = [:]) {
        guard hands != shown?.hands else { return }
        shown = hands.map { ($0, labels) }
        if pageLoaded { startSending() }
    }

    private func pageLoadedChanged(_ loaded: Bool) {
        pageLoaded = loaded
        if loaded, shown != nil { startSending() }
    }

    /// Starts a task that tells the page what is shown as it runs.
    private func startSending() {
        Task { await roll.page.rhythm(shown?.hands, labels: shown?.labels ?? [:]) }
    }
}
