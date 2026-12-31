import Foundation

/// What a take begins with, for every piece alike: off until the musician turns it on, then on until they turn it off; kept on this iPad.
@MainActor
final class TakeSwitch: ObservableObject {
    /// «Отсчёт перед записью» (kit rules, «Отсчёт»; canvas B-48, PD-12). Before the notes it is the metronome that counts (`Metronome.counts`).
    static let countIn = TakeSwitch("motiff.countIn")
    /// «Играть со звуком» (behavior.ru.md, part 10; canvas TL-02): the notes sound with the take, after its count.
    static let withSound = TakeSwitch("motiff.takeWithSound")

    let key: String
    @Published var on: Bool {
        didSet { store.set(on, forKey: key) }
    }
    private let store: UserDefaults

    init(_ key: String, store: UserDefaults = .standard) {
        self.key = key
        self.store = store
        on = store.bool(forKey: key)
    }
}
