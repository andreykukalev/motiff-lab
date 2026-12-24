import Foundation

/// «Отсчёт» (brief 4.4.16; canvas PS-04, B-44, B-48): whether a bar is counted before the notes sound and before a take.
/// One switch for every piece, off until the musician turns it on, then on until they turn it off; kept on this iPad.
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

    /// The count `report` told, as it is heard `seconds` after it; nil once there is none.
    func show(_ report: CountInReport?, after seconds: Double = 0) {
        let now = report.map { Shown(count: $0.count, sounding: $0.heard(after: seconds)) }
        if now != shown { shown = now }
    }
}
