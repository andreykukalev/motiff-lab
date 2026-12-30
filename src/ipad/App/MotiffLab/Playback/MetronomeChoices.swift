import Foundation

/// «Когда щёлкает» (kit rules, «Отсчёт»; canvas IN-27): what of a start by Play the metronome clicks. Every choice has the
/// dots at the top; the metronome with no notes sounding clicks whatever is chosen.
enum ClickWhen: String, CaseIterable, Sendable {
    /// «Отсчёт и музыка», until the musician chooses.
    case both
    /// «Только отсчёт»: the clicks fade over the first bar of the music.
    case count
    /// «Только музыка»: the notes come in at once.
    case music

    /// Whether a start is counted.
    var counts: Bool { self != .music }
}

/// Whether the beats are heard, seen as the dots at the top, or both («Слышно и видно», «Только слышно», «Только видно»).
enum ClickSense: String, CaseIterable, Sendable {
    case both, heard, seen
}

/// When and how the metronome clicks, the musician's choices for every piece, kept on this iPad.
@MainActor
final class MetronomeChoices: ObservableObject {
    static let keys = ["motiff.metronome.when", "motiff.metronome.sense"]

    @Published var when: ClickWhen {
        didSet { keep(when.rawValue, Self.keys[0]) }
    }
    @Published var sense: ClickSense {
        didSet { keep(sense.rawValue, Self.keys[1]) }
    }
    /// The metronome's, which sounds another choice at once.
    var changed: () -> Void = {}
    private let store: UserDefaults

    init(store: UserDefaults) {
        self.store = store
        when = store.string(forKey: Self.keys[0]).flatMap(ClickWhen.init) ?? .both
        sense = store.string(forKey: Self.keys[1]).flatMap(ClickSense.init) ?? .both
    }

    /// The pattern's places as the engine clicks them with the notes.
    func marked(_ track: ClickTrack) -> ClickTrack {
        var track = track
        track.heard = sense != .seen
        track.fades = when == .count
        return track
    }

    private func keep(_ value: String, _ key: String) {
        store.set(value, forKey: key)
        changed()
    }
}
