import Combine
import Foundation

/// A take heard again (brief 4.9.6; canvas O-03): one take, the newest and the one before it, or a take and then the notes, each once, with the recording's
/// own player (`RecordingPlayer`) and, where «Слышать щелчок» is on, the click it was recorded to (`TakeClicks`). One sound at a time: it stops the
/// notes' as it begins.
@MainActor
final class PolkaTakeSound: ObservableObject {
    /// The take that sounds now, by its id.
    @Published private(set) var playing: String?
    /// Stops the notes' sound.
    var stopNotes: () -> Void = {}
    /// Where a take's sound is; nil where none is kept.
    var file: (Take) -> URL? = { _ in nil }
    /// Called where a take's sound cannot be read.
    var unreadable: () -> Void = {}
    private let clicks = TakeClicks()
    private var player: RecordingPlayer?
    private var heard: AnyCancellable?
    /// The takes still to sound after the one that does, and what sounds after them.
    private var queue: [Take] = []
    private var then: (() -> Void)?

    /// Sounds `takes` one after another, then calls `then`. Stops whatever sounds.
    func play(_ takes: [Take], then: (() -> Void)? = nil) {
        stop()
        stopNotes()
        queue = takes
        self.then = then
        next()
    }

    /// Whatever take sounds stops, and nothing follows it.
    func stop() {
        (queue, then) = ([], nil)
        silence()
        if playing != nil { playing = nil }
    }

    private func next() {
        silence()
        guard !queue.isEmpty else {
            let then = then
            stop()
            then?()
            return
        }
        let take = queue.removeFirst()
        guard let file = file(take) else { return failed() }
        let player = RecordingPlayer()
        self.player = player
        playing = take.id
        Task {
            await player.load(file)
            let click = await Self.clickBar(of: take)
            guard self.player === player else { return }
            guard player.ready else { return failed() }
            heard = player.$state.drop(while: { $0 != .playing }).filter { $0 == .stopped }.first()
                .receive(on: DispatchQueue.main).sink { [weak self, weak player] _ in
                    // Taken by a call, nothing follows it.
                    if player?.halt == .interrupted { self?.stop() } else { self?.next() }
                }
            player.playOnce(RecordingSegment(start: 0, end: player.length))
            if let click, let kept = take.click { clicks.start(click, bpm: kept.bpm, at: kept.seconds) }
        }
    }

    private func failed() {
        stop()
        unreadable()
    }

    /// The bar of the pattern a take was recorded with, from music-core, when its click is to be heard again
    /// («Слышать щелчок»); nil for any other take.
    private static func clickBar(of take: Take) async -> ClickBar? {
        guard let kept = take.click, kept.heard, let pattern = kept.clickPattern else { return nil }
        return await PieceCore.clickBar(facadeRequest(pattern.fields(beats: kept.beats))).map { ClickBar($0) }
    }

    private func silence() {
        clicks.stop()
        heard = nil
        player?.shutdown()
        player = nil
    }
}
