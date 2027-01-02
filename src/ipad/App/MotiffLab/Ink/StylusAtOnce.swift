import Foundation

/// «Стилус сразу пишет» (behavior.md, 4.11.9): with it on the stylus always leaves a trace on the sheet, whether the pencil is on or not,
/// and the pencil's button only opens and closes its panel. One switch for every piece, off at first, kept on this iPad.
@MainActor
final class StylusAtOnce: ObservableObject {
    static let shared = StylusAtOnce()
    static let onKey = "motiff.stylus.atonce"

    @Published var on: Bool {
        didSet { store.set(on, forKey: Self.onKey) }
    }
    private let store: UserDefaults

    init(store: UserDefaults = .standard) {
        self.store = store
        on = store.bool(forKey: Self.onKey)
    }
}
