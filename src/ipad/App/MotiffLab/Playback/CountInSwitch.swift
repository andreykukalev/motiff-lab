import Foundation
import QuartzCore

/// «Отсчёт перед записью» (kit rules, «Отсчёт»; canvas B-48, PD-12): whether a take is counted first. Before the notes it is the
/// metronome that counts (`Metronome.counts`). One switch for every piece, off until the musician turns it on, then on until they turn it off; kept on this iPad.
@MainActor
final class CountInSwitch: ObservableObject {
    static let shared = CountInSwitch()
    static let key = "motiff.countIn"

    @Published var on: Bool {
        didSet { store.set(on, forKey: Self.key) }
    }
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        on = store.bool(forKey: Self.key)
    }
}

/// The count as it is heard, for the beats at the top of the screen: published only as the beat changes, never with each
/// position report, so nothing but the beats is drawn again. The player's and a take's each have one.
@MainActor
final class CountInBeats: ObservableObject {
    struct Shown: Equatable {
        let count: CountIn
        /// The beat sounding, as an index into the count's beats; nil before the first is heard.
        let sounding: Int?
    }

    /// Nil while nothing is counted.
    @Published private(set) var shown: Shown?
    /// The count told last and when it is over to the ear.
    private var last: (report: CountInReport, over: CFTimeInterval)?

    /// The count `report` told, as it is heard `seconds` after it. Once there is none it goes at once, or with `music`, which
    /// came in after it, as the music is heard: the sound may still be on its way to the headphones.
    func show(_ report: CountInReport?, after seconds: Double = 0, music: Bool = false, now: CFTimeInterval = CACurrentMediaTime()) {
        if let report {
            last = (report, now + report.seconds - seconds)
        } else if !music || last.map({ $0.over <= now }) == true {
            last = nil
        }
        let next = last.map { Shown(count: $0.report.count, sounding: $0.report.heard(after: $0.report.seconds - ($0.over - now))) }
        if next != shown { shown = next }
    }
}
