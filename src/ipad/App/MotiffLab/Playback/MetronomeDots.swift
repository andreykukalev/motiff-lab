import Foundation
import QuartzCore

/// The dots of the beats at the top of a piece's screen while the metronome is on (kit rules, «Точки долей»; canvas NE-10,
/// NE-11, NE-13): each lights as its click is heard, the headphones' delay counted in, and stays lit until the next one. With
/// the notes the beats come from their player (`take`), the metronome alone is asked of its clock. Published only as a dot
/// changes, so nothing but the dots is drawn again. The metronome owns it and says what it follows.
@MainActor
final class MetronomeDots: ObservableObject {
    struct Shown: Equatable {
        /// The bar's beats.
        let beats: Int
        /// The beat heard now, from 0; nil before the first and in a bar that does not click.
        let now: Int?
        /// The bar does not click: its dots are hollow and stand.
        let silent: Bool
    }

    /// Whose beats the dots are.
    enum Following {
        case nothing
        case notes
        /// The metronome's own, as they are heard now.
        case clock(@MainActor () -> ClickBeat?)

        func same(as other: Following) -> Bool {
            switch (self, other) {
            case (.nothing, .nothing), (.notes, .notes), (.clock, .clock): true
            default: false
            }
        }
    }

    /// Nil while no dots are shown.
    @Published private(set) var shown: Shown?
    private var following = Following.nothing
    private var beats = 0
    /// Beats rendered and still on their way to the ear, with when they are heard.
    private var coming: [(beat: ClickBeat, at: CFTimeInterval)] = []
    private var looking: Task<Void, Never>?
    /// How often a beat is looked for: as often as the screen is drawn.
    private static let look = Duration.milliseconds(16)

    /// Follows `next` from here on, in bars of `beats` until a beat says its own; what it follows already goes on undisturbed.
    func follow(_ next: Following, beats: Int) {
        if beats == self.beats, next.same(as: following) { return }
        following = next
        self.beats = beats
        coming.removeAll()
        looking?.cancel()
        looking = nil
        if case .nothing = next {
            shown = nil
            return
        }
        show(nil)
        looking = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.look)
                guard !Task.isCancelled else { return }
                self?.step(at: CACurrentMediaTime())
            }
        }
    }

    /// A beat of the notes, heard at `time`.
    func take(_ beat: ClickBeat, at time: CFTimeInterval) {
        if case .notes = following { coming.append((beat, time)) }
    }

    /// Shows what is heard at `time`.
    func step(at time: CFTimeInterval) {
        switch following {
        case .nothing: break
        case .clock(let heard): show(heard())
        case .notes:
            guard let last = coming.lastIndex(where: { $0.at <= time }) else { return }
            show(coming[last].beat)
            coming.removeFirst(last + 1)
        }
    }

    private func show(_ beat: ClickBeat?) {
        let next = beat.map { Shown(beats: $0.of, now: $0.sounds ? $0.index : nil, silent: !$0.sounds) } ?? Shown(beats: beats, now: nil, silent: false)
        if next != shown { shown = next }
    }
}
