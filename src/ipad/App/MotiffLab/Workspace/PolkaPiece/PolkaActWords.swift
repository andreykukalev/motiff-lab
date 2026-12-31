import Foundation

/// A place as the app's line names it: its name with its bars, and the bars for VoiceOver.
struct PolkaActPlace: Equatable {
    let name: PlaceName
    let spokenBars: String

    /// «Тема, 1–8», «5–8»; said «Тема, такты 1–8», «такты 5–8».
    var words: SaidWords {
        guard name.own else { return SaidWords(shown: name.name, spoken: spokenBars) }
        return SaidWords(shown: "\(name.name), \(name.bars)", spoken: "\(name.name), \(spokenBars)")
    }
}

/// What one action did.
enum PolkaDeed: Equatable {
    case chose(PolkaActPlace)
    case showed(PolkaActPlace)
    case played
    case stopped
    /// The tempo, as it is shown and said.
    case setTempo(SaidWords)
    case setRepeat(Bool)
    case setHands(PlayerHands)
    /// Two places side by side, in the words of the plate over them.
    case besideEachOther(String)
    case labelled(String, PolkaActPlace)
    /// A place put in the bookmarks, under a name or by its bars.
    case bookmarked(String?, PolkaActPlace)
    /// A phrase's boundary at a position; nil at the piece's end.
    case bounded(BarBeat?)
    case couldNot(PolkaActTrouble)
}

/// Why an action could not be done.
enum PolkaActTrouble: Equatable {
    case unknown
    case recordingOpen
    /// Notes that are not the main ones are on the screen.
    case othersOpen
    case sightReading
    /// The window «Падающие ноты» stands over the notes.
    case windowOpen
    case noPlaceToRepeat
    /// In the words the shelf says it.
    case soundWaits(String)
    /// The app is not on the screen.
    case away
    case notPlayed
    /// The tempo is not changed under a take being recorded.
    case takeGoesOn
    case silent
    /// The tempo it stayed at, already the limit.
    case fastest(SaidWords)
    case slowest(SaidWords)
    case handsTogether
    case tooLong(PolkaActPlace)
    case notChosen(PolkaActPlace)
    case notLabelled(String)
    case notBookmarked
    case noBoundary

    fileprivate func words(_ text: UIText) -> SaidWords {
        func same(_ words: String) -> SaidWords { SaidWords(shown: words, spoken: words) }
        switch self {
        case .soundWaits(let why): return same(text.format("polkaPiece.assistant.couldNot.play.why", why))
        case .fastest(let tempo): return tempo.map { text.format("polkaPiece.assistant.couldNot.fastest", $0) }
        case .slowest(let tempo): return tempo.map { text.format("polkaPiece.assistant.couldNot.slowest", $0) }
        case .notLabelled(let name): return same(text.format("polkaPiece.assistant.couldNot.label", name))
        case .tooLong(let place): return place.words.map { text.format("polkaPiece.assistant.couldNot.tooLong", $0, text.count("polkaPiece.barCount", ScoreSelection.mostBars)) }
        case .notChosen(let place): return place.words.map { text.format("polkaPiece.assistant.couldNot.choose", $0) }
        default: return same(text[plain])
        }
    }

    /// The key of the words that say it with nothing to fill in.
    private var plain: String {
        switch self {
        case .recordingOpen: "polkaPiece.assistant.couldNot.recording"
        case .othersOpen: "polkaPiece.assistant.couldNot.others"
        case .sightReading: "polkaPiece.assistant.couldNot.sight"
        case .windowOpen: "polkaPiece.assistant.couldNot.window"
        case .noPlaceToRepeat: "polkaPiece.assistant.couldNot.repeat"
        case .away: "polkaPiece.assistant.couldNot.away"
        case .notPlayed: "polkaPiece.assistant.couldNot.play"
        case .silent: "polkaPiece.assistant.couldNot.silent"
        case .takeGoesOn: "polkaPiece.assistant.couldNot.take"
        case .notBookmarked: "polkaPiece.assistant.couldNot.bookmark"
        case .handsTogether: "polkaPiece.assistant.couldNot.hands"
        case .noBoundary: "polkaPiece.assistant.couldNot.boundary"
        default: "polkaPiece.assistant.couldNot.any"
        }
    }
}

extension SaidWords {
    /// Both ways written into the same sentence.
    func map(_ sentence: (String) -> String) -> SaidWords {
        SaidWords(shown: sentence(shown), spoken: sentence(spoken))
    }
}

/// The app's one line of what a question had done (canvas B-24e), from what really happened and never the model's words:
/// «Тема, 1–8, звучит по кругу, ♪ = 86 (0.6×).» while it sounds, else each change said by itself; then what could not be done and
/// why. Pure.
struct PolkaActWords {
    /// What sounded once the last action was done.
    struct Sounding: Equatable {
        /// The chosen place; nil while the piece plays from the cursor.
        let place: PolkaActPlace?
        let repeats: Bool
    }

    let text: UIText

    func line(_ deeds: [PolkaDeed], sounding: Sounding?) -> SaidWords? {
        var sentences: [SaidWords] = []
        if let sounding, deeds.contains(where: \.isHeard) {
            sentences.append(sounds(sounding, deeds))
        } else {
            // Said once, as it was left: a tempo set twice is one tempo.
            sentences += PolkaDeed.heardKinds.compactMap { kind in deeds.last(where: kind).map(said) }
        }
        sentences += deeds.filter { !$0.isHeard }.map(said)
        guard !sentences.isEmpty else { return nil }
        return SaidWords(shown: sentences.map { Self.sentence($0.shown) }.joined(separator: " "),
                         spoken: sentences.map { Self.sentence($0.spoken) }.joined(separator: " "))
    }

    /// «Тема, 1–8, звучит по кругу, ♪ = 86 (0.6×), правая рука»: the tempo, the repeat off and the hand where the question set them.
    private func sounds(_ sounding: Sounding, _ deeds: [PolkaDeed]) -> SaidWords {
        var how: [String] = []
        var hand = ""
        if sounding.repeats { how.append(text["polkaPiece.assistant.done.loop"]) }
        if !sounding.repeats, sounding.place != nil, deeds.contains(.setRepeat(false)) { how.append(text["polkaPiece.assistant.done.once"]) }
        if case .setHands(let hands)? = deeds.last(where: { if case .setHands = $0 { true } else { false } }) {
            hand = ", " + text["polkaPiece.assistant.done.hand.\(hands.rawValue)"]
        }
        let begun = sounding.place.map { place in
            place.words.map { text.format(place.name.own ? "polkaPiece.assistant.done.sounds.named" : "polkaPiece.assistant.done.sounds.bars", $0) }
        } ?? said(.played)
        var tempo = SaidWords(shown: "", spoken: "")
        if case .setTempo(let set)? = deeds.last(where: { if case .setTempo = $0 { true } else { false } }) { tempo = set.map { ", " + $0 } }
        let round = how.map { " " + $0 }.joined()
        return SaidWords(shown: begun.shown + round + tempo.shown + hand, spoken: begun.spoken + round + tempo.spoken + hand)
    }

    private func said(_ deed: PolkaDeed) -> SaidWords {
        func same(_ words: String) -> SaidWords { SaidWords(shown: words, spoken: words) }
        switch deed {
        case .chose(let place): return place.words.map { text.format("polkaPiece.newPlace", $0) }
        case .showed(let place): return place.words.map { text.format("polkaPiece.assistant.done.shown", $0) }
        case .played: return same(text["polkaPiece.assistant.sounds"])
        case .stopped: return same(text["polkaPiece.assistant.done.stopped"])
        case .setTempo(let tempo): return tempo.map { text.format("polkaPiece.assistant.done.tempo", $0) }
        case .setRepeat(let on): return same(text[on ? "polkaPiece.assistant.done.repeat.on" : "polkaPiece.assistant.done.repeat.off"])
        case .setHands(let hands): return same(text.format("polkaPiece.assistant.done.hands", text["polkaPiece.assistant.done.hand.\(hands.rawValue)"]))
        case .besideEachOther(let title): return same(text.format("polkaPiece.compare.done", title))
        case let .labelled(name, place): return place.words.map { text.format("polkaPiece.assistant.done.label", name, $0) }
        case let .bookmarked(name, place):
            return place.words.map { place in name.map { text.format("polkaPiece.assistant.done.bookmark.named", $0, place) } ?? text.format("polkaPiece.assistant.done.bookmark", place) }
        case .bounded(let at): return boundary(at)
        case .couldNot(let trouble): return trouble.words(text)
        }
    }

    /// «Граница фразы: 9.», «Граница фразы: 6.2»; at the piece's end, in words.
    private func boundary(_ at: BarBeat?) -> SaidWords {
        guard let at else { return SaidWords(shown: text["polkaPiece.assistant.done.boundary.end"], spoken: text["polkaPiece.assistant.done.boundary.end"]) }
        let place = at.beat == 1 && at.part == nil ? SaidWords(shown: barsSpan(at.bar, at.bar, pickupBeat: nil), spoken: barsText(at.bar, at.bar, text))
            : SaidWords(shown: at.text, spoken: at.words(text))
        return place.map { text.format("polkaPiece.assistant.done.boundary", $0) }
    }

    /// With a capital and its full stop, which a bar's numeral («9.») already has.
    private static func sentence(_ words: String) -> String {
        let begun = words.prefix(1).uppercased() + words.dropFirst()
        return begun.hasSuffix(".") ? begun : begun + "."
    }
}

private extension PolkaDeed {
    /// What the playing sound says in one sentence, in the order it is said in while nothing sounds.
    static let heardKinds: [(PolkaDeed) -> Bool] = [
        { if case .stopped = $0 { true } else { false } },
        { if case .chose = $0 { true } else { false } },
        { if case .setHands = $0 { true } else { false } },
        { if case .setTempo = $0 { true } else { false } },
        { if case .setRepeat = $0 { true } else { false } },
        { if case .played = $0 { true } else { false } },
    ]

    var isHeard: Bool { Self.heardKinds.contains { $0(self) } }
}
