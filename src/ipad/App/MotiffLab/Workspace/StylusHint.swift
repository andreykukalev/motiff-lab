import UIKit

/// The one hint of the stylus (behavior.md, 4.11.9, «Первый раз»; canvas ST-17): after the first stroke kept with the pencil's panel closed it says, once on this iPad, for
/// the kit's time how the palette opens, by the squeeze where the stylus is an Apple Pencil Pro whose squeeze the iPad leaves to the
/// app, else by the tip held. Whoever has opened the palette already is told nothing.
@MainActor
final class StylusHint: ObservableObject {
    static let givenKey = "motiff.stylus.hinted"

    enum Way: String, CaseIterable {
        case squeeze, hold
    }

    @Published private(set) var shows: Way?
    /// The stylus is squeezed, and the iPad leaves the squeeze to the app (told as it comes to the sheet).
    var squeezes = false
    /// The stroke written last is the stylus's, not a finger's (told as either comes to the sheet).
    var byStylus = false
    private var going: Task<Void, Never>?
    private let defaults: UserDefaults
    private let stays: TimeInterval

    init(defaults: UserDefaults = .standard, stays: TimeInterval = PolkaBehavior.messageDuration) {
        self.defaults = defaults
        self.stays = stays
    }

    /// A stroke was kept.
    func wrote() {
        guard !defaults.bool(forKey: Self.givenKey) else { return }
        defaults.set(true, forKey: Self.givenKey)
        shows = squeezes ? .squeeze : .hold
        going = Task { [weak self, stays] in
            try? await Task.sleep(for: .seconds(stays))
            self?.shows = nil
        }
    }

    /// The palette was opened: there is nothing more to say.
    func known() {
        defaults.set(true, forKey: Self.givenKey)
        going?.cancel()
        if shows != nil { shows = nil }
    }
}
