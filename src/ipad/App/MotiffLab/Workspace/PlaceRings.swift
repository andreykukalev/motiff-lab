import Combine
import UIKit

/// When the rings at the place's edges show (behavior.md, 4.11.9; canvas ST-08; #1302): while the place's panel is open, and for the
/// kit's time after the musician chose the place, moved its edge or touched one with a finger. The stylus' first stroke aside and
/// the sound send them away sooner. The one writer of `ScoreController.placeHandles`.
@MainActor
final class PlaceRings {
    /// The place's panel is open and seen: they stay as long as it.
    var panelOpen = false {
        didSet { show() }
    }
    private weak var score: ScoreController?
    /// The time they have left; nil once it is over.
    private var stay: Task<Void, Never>?
    private var choosing: AnyCancellable?
    private let stays: TimeInterval

    init(stays: TimeInterval = PolkaStylusMeasure.edgeStays) {
        self.stays = stays
    }

    /// Follows the score's place. Once, as the score is made.
    func follow(_ score: ScoreController) {
        self.score = score
        choosing = score.selectionModel.chose.sink { [weak self] in self?.come() }
        show()
    }

    /// The place was chosen or its edge touched: they show, for the kit's time from now; while VoiceOver runs they do not go with time.
    func come() {
        stay?.cancel()
        stay = Task { [weak self, stays] in
            try? await Task.sleep(for: .seconds(stays))
            if !Task.isCancelled, !UIAccessibility.isVoiceOverRunning { self?.go() }
        }
        show()
    }

    /// The stylus writes aside, the sound starts, or their time is over.
    func go() {
        stay?.cancel()
        stay = nil
        show()
    }

    private func show() {
        score?.placeHandles = panelOpen || stay != nil
    }
}
