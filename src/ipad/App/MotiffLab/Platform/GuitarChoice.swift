import Foundation

/// The instrument the piece's notes show for, as the player chose it in «Инструмент» (version 1.9, и-1; ADR 0038; UX
/// «Гитара в приложении» 1а/3а): the piano, or the guitar with its level, capo, notation and fingering. Kept on this iPad
/// for each piece (`motiff.guitar.<project id>`), as the notes' view is kept (`ViewStates`), never in the project file or
/// online: a guitar version is a view worked out from the notes (the version plan's decision 4). The Pro part (Andrei,
/// 2026-12-02, 2б): every level but «Мелодия», a capo set by hand and «Ниже по грифу» need Pro (`asksPro`); what is asked of
/// music-core is what the account allows (`allowed(pro:)`).
struct GuitarChoice: Codable, Equatable, Sendable {
    enum Instrument: String, Codable, CaseIterable, Sendable {
        case piano, guitar
    }

    /// `guitar.view`'s "level".
    enum Level: String, Codable, CaseIterable, Sendable {
        case melody, melodyAndBass, melodyAndChords
    }

    /// `guitar.view`'s "display": the notes over the tablature, the tablature alone, the notes alone.
    enum Display: String, Codable, CaseIterable, Sendable {
        case both, tab, notes
    }

    /// `guitar.view`'s "strategy": «Удобная» or «Ниже по грифу».
    enum Strategy: String, Codable, CaseIterable, Sendable {
        case comfortable, low
    }

    var instrument = Instrument.piano
    var level = Level.melody
    /// A fret from 1 to `maxCapo`, 0 for none, or nil for «Авто» (music-core chooses it at «Мелодия и аккорды»).
    var capo: Int?
    var display = Display.both
    var strategy = Strategy.comfortable

    /// The highest fret a capo is offered on (`GuitarInstrument.MaxCapo`).
    static let maxCapo = 7

    var guitar: Bool { instrument == .guitar }

    /// Whether the choice, made from `before` (what shows, `GuitarViewModel.allowed`), asks for a Pro part: a level but
    /// «Мелодия», a capo set by hand or «Ниже по грифу» newly chosen. A Pro part left as it was, or a free one chosen in its
    /// place, asks for nothing.
    func asksPro(from before: GuitarChoice) -> Bool {
        (level != before.level && level != .melody) || (capo != before.capo && capo != nil)
            || (strategy != before.strategy && strategy != .comfortable)
    }

    /// What the account allows of it: as chosen with Pro, else the free guitar view (the melody, the capo music-core
    /// chooses, comfortable), the instrument and the notation as chosen.
    func allowed(pro: Bool) -> GuitarChoice {
        guard !pro else { return self }
        return GuitarChoice(instrument: instrument, display: display)
    }

    /// What sounds of it (`playback` with "of": "guitar"): the level, the capo and the fingering; nil on the piano.
    var play: GuitarPlay? {
        guitar ? GuitarPlay(level: level, capo: capo, strategy: strategy) : nil
    }

    /// The device's key for a piece's choice, by its project id.
    static func key(_ id: String) -> String { "motiff.guitar.\(id)" }

    /// The piece's choice kept on this device; the piano when none was, or it cannot be read.
    static func saved(_ id: String, in defaults: UserDefaults = .standard) -> GuitarChoice {
        guard let data = defaults.data(forKey: key(id)), let choice = try? JSONDecoder().decode(GuitarChoice.self, from: data) else { return GuitarChoice() }
        return choice
    }

    /// Keeps the piece's choice on this device.
    func keep(_ id: String, in defaults: UserDefaults = .standard) {
        defaults.set(try? JSONEncoder().encode(self), forKey: Self.key(id))
    }
}

/// What of a guitar version sounds: music-core's `playback` with "of": "guitar" and `guitar.view`'s "level", "capo" and
/// "strategy", so the player hears what the page shows.
struct GuitarPlay: Equatable, Sendable {
    var level: GuitarChoice.Level
    var capo: Int?
    var strategy: GuitarChoice.Strategy

    /// The fields `guitar.view` and `playback` take: the capo a fret, or "auto".
    var fields: [String: Any] {
        ["level": level.rawValue, "capo": capo.map { $0 as Any } ?? "auto", "strategy": strategy.rawValue]
    }
}

/// What sounds on a guitar view (v1.9 и-4): the version `play` asks of music-core (`playback` "of": "guitar"), or nil for
/// the notes on the page as they are, a guitar draft's, which music-core keeps at the guitar's pitches.
struct GuitarSound: Equatable, Sendable {
    let play: GuitarPlay?
}

/// A trial of Insights' «Гитара» (UX «Гитара в приложении», «Инсайты»; v1.9 и-4): the version shown another way, tried on
/// the page and taken back with «Как было». «Без каподастра» while a capo is used, «Ниже по грифу» while the fingering is
/// «Удобная»; both are Pro, as the same choices in «Инструмент» (a capo set by hand, the second fingering).
enum GuitarTrial: String, CaseIterable, Sendable {
    case noCapo, lower

    /// The trials offered for `capo` (the fret the version on the page uses) and what shows (`allowed`).
    static func offered(capo: Int, _ allowed: GuitarChoice) -> [GuitarTrial] {
        allCases.filter { trial in
            switch trial {
            case .noCapo: capo > 0
            case .lower: allowed.strategy == .comfortable
            }
        }
    }

    /// The choice as the trial changes it.
    func apply(_ choice: inout GuitarChoice) {
        switch self {
        case .noCapo: choice.capo = 0
        case .lower: choice.strategy = .low
        }
    }
}
