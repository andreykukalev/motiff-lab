import Combine
import Foundation
import WebKit

/// The bars in the notes' view as VoiceOver has them (PolkaPieceNotes): each lies over its bar wherever the notes are.
/// Where they are drawn is read from the page once for each of its layouts (`DrawnPlaces.layouts`; #1227: a piece opened
/// is laid out again, by its size and by the room its panels leave, with the same pages in view), and a scroll or a zoom,
/// which lays nothing out, only moves what was read. Nothing is read or followed while VoiceOver is off.
@MainActor
final class PolkaSpokenBars: ObservableObject {
    @Published private(set) var bars: [PolkaPieceNotes.SpokenBar] = []
    private let score: ScoreController
    private let player: Player
    /// Every bar in the document's pixels, as the page last told them.
    private var drawn: [PolkaPieceBarFrame] = []
    private var reading: Task<Void, Never>?
    /// What moves the bars, empty while VoiceOver is off.
    private var following: Set<AnyCancellable> = []

    init(score: ScoreController, player: Player) {
        self.score = score
        self.player = player
    }

    /// Follows the bars while `on` (VoiceOver runs); without it there are none. Called again with the same it does nothing.
    func follow(_ on: Bool) {
        guard on == following.isEmpty else { return }
        guard on else {
            following = []
            reading?.cancel()
            drawn = []
            return place()
        }
        // Each tells its value as it is followed too, so the first reading comes of itself.
        score.drawnPlaces.$layouts.sink { [weak self] _ in self?.read() }.store(in: &following)
        score.webView.scrollView.publisher(for: \.contentOffset).sink { [weak self] _ in self?.place() }.store(in: &following)
        // The bars' printed numbers come with the sound; on the next turn, as the sink runs before the value is set.
        player.$ready.removeDuplicates().sink { [weak self] _ in Task { self?.place() } }.store(in: &following)
    }

    /// Reads where the page drew the bars; a reading of the layout before is dropped. Changes `drawn` and `bars`.
    private func read() {
        reading?.cancel()
        reading = Task { [weak self, score] in
            let read = await PolkaPieceBarFrame.drawn(in: score)
            guard !Task.isCancelled, let self else { return }
            drawn = read
            place()
        }
    }

    /// The bars in the notes' room where the scroll and the zoom have them now. Changes `bars`.
    private func place() {
        let room = CGRect(origin: .zero, size: score.webView.bounds.size)
        let now: [PolkaPieceNotes.SpokenBar] = drawn.compactMap { bar in
            let frame = score.inView(bar.frame)
            guard frame.intersects(room), let number = player.barNumber(at: bar.tick) else { return nil }
            return PolkaPieceNotes.SpokenBar(id: bar.tick, number: number, frame: frame)
        }
        if now != bars { bars = now }
    }
}
