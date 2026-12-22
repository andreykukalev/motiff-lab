import SwiftUI

/// What a card says of a piece's music, in words (kit rules, «Библиотека: карточка пьесы»; canvas L2-01…L2-06, B-12):
/// «ля минор · 3/4», a key the app read from the notes as «≈ ля минор» (VoiceOver: «предположительно ля минор»), with
/// «♩ = 72» for a recent piece; «нот пока нет» for a piece without notes (brief 4.1.2: the summary is only a piece with
/// notes'); «Ваше место», where the piece opens: a place that is exactly one of the musician's own phrases or parts by
/// their name of it, in their hand, or «Фраза 3», «Часть 2а» without one (kit rules 108, «Справа»; Andrei's answer 3 of
/// 22.12; canvas L2-01, B-12), any other place «1–16», «33.» (kit, «Такты числами»; for VoiceOver «такты 1–16»,
/// «такт 33»), «начало», a PDF's «страница 3», a recording's «3:12 записи», or that it was never opened. Only what music-core worked out (`PolkaPieceCard`) or the
/// device keeps (the PDF's page, the place in a recording) is said; nothing is guessed.
enum PolkaLibraryFactsWords {
    static let separator = " · "
    /// The kit's sign of a key the app assumed («≈ ре минор»).
    static let approx = "≈ "

    /// Where a piece opens, as far as the library knows it.
    enum Place: Equatable {
        /// The bars of its resume point, written in numerals and said in words (`placeWords`).
        case bars(Int, Int)
        /// The musician's own phrase or part its resume point is exactly: «Фраза 3» or «Часть 2а» (`kind`), their
        /// name of it (nil for none) and its bars, which VoiceOver says after it.
        case own(kind: String, name: String?, firstBar: Int, lastBar: Int)
        /// Another place in words: the piece's start, a PDF's page, a recording's time.
        case at(String)
        /// Never worked from: «ещё не открывали».
        case notOpened
        /// Its card not read yet: «—», no value made up.
        case unknown // E-polka-library-1
    }

    /// «ля минор · 3/4», «≈ ля минор · 3/4» for a key the app assumed; nil before the card is read, or when it names neither.
    static func line(_ card: PolkaPieceCard?) -> String? {
        guard let card else { return nil }
        let key = card.key.map { card.keyInferred ? approx + $0 : $0 }
        let parts = [key, card.meter].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// What «Сведения о пьесе» says of the music (Andrei's answer 7 of 21.12: the key, metre and «♩ = 72» of the piece
    /// screen's former top line): «≈ ля минор · 3/8 · ♩ = 72», or with `spoken` the key the app assumed in words; nil
    /// before the card is read and for a piece without notes.
    static func music(_ card: PolkaPieceCard?, spoken: Bool = false, text: UIText) -> String? {
        guard let card else { return nil }
        var key = card.key
        if card.keyInferred { key = key.map { spoken ? text.format("polkaLibrary.key.inferred.spoken", $0) : approx + $0 } }
        let tempo = card.tempo.map { TempoReading.mark(TempoReading.quarterNote, String($0)) }
        let parts = [key, card.meter, tempo].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// «Ваше место» (kit rules, «Справа»).
    static func place(_ card: PolkaPieceCard?, entry: LibraryEntry, text: UIText, defaults: UserDefaults = .standard) -> Place {
        if entry.withoutNotes {
            let page = entry.project.map { defaults.integer(forKey: ViewStates.pdfPageKey($0)) } ?? 0
            return page > 0 ? .at(text.format("polkaLibrary.stopped.page", String(page))) : .notOpened
        }
        if let recording = entry.recording {
            // Where the recording opens, as this iPad keeps it (E-polka-library-1; Andrei's answer 4 of 18.12).
            let kept = entry.project.flatMap { ViewStates.recordingPlace($0, recording, in: defaults) }
            // At its start it says «начало», as the notes' card does.
            return kept.map { .at($0 == 0 ? text["polkaLibrary.stopped.start"]
                : text.format("polkaLibrary.stopped.recording", SourceLayers.duration($0))) } ?? .notOpened
        }
        guard entry.sources.contains(.notes), let card else { return .unknown }
        guard let stopped = card.stopped else { return .notOpened }
        if stopped.start { return .at(text["polkaLibrary.stopped.start"]) }
        guard let phrase = stopped.phrase else { return .bars(stopped.firstBar, stopped.lastBar) }
        return .own(kind: PhrasePlace.kind(number: phrase.number, part: phrase.part, text), name: phrase.name,
                    firstBar: stopped.firstBar, lastBar: stopped.lastBar)
    }

    /// «Ваше место» as the card shows its value: the place, «—» or «ещё не открывали»; `spoken`, as VoiceOver says
    /// it («Фраза 1, тема, такты 1–4», as the sheet's number is said). The card does not know the beat a pickup starts
    /// on, so a place from one is «0–4» (E-captions-1).
    static func placeWords(_ place: Place, spoken: Bool = false, text: UIText) -> String {
        switch place {
        case let .bars(first, last): spoken ? barsText(first, last, text) : barsSpan(first, last, pickupBeat: nil)
        case let .own(kind, name, first, last):
            spoken ? [kind, name, barsText(first, last, text)].compactMap { $0 }.joined(separator: ", ") : name ?? kind
        case .at(let words): words
        case .notOpened: text["polkaLibrary.place.notOpened"]
        case .unknown: text["polkaLibrary.stopped.none"]
        }
    }

    /// «Ваше место» as a card draws its value: the musician's name of their phrase or part in their hand, the pencil's
    /// colour and the size a phrase's name has in the notes (kit rules 108, «Справа»: «рукописным шрифтом цветом
    /// карандаша»); anything else in `plain` and `colour`.
    static func placeText(_ place: Place, plain: PolkaTextStyle, colour: Color, text: UIText) -> Text {
        let words = Text(placeWords(place, text: text))
        if case .own(_, _?, _, _) = place {
            return words.font(PolkaType.handMark.sized(PolkaMeasure.phraseName).font).foregroundStyle(PolkaColor.pencil)
        }
        return words.font(plain.font).foregroundStyle(colour)
    }

    /// How «Продолжить» shares out `place` (canvas B-12): an own phrase or part stands beside the title by its name, as
    /// on every card, with its bars at the end; any other place stands at the end alone.
    static func continuing(_ place: Place) -> (beside: Place?, end: Place) {
        guard case let .own(_, _, first, last) = place else { return (nil, place) }
        return (place, .bars(first, last))
    }

    /// How it was played when the musician stopped («70 % · повтор», «левая рука»; canvas B-12's «Продолжить», and a
    /// recent card's second line): only what differs from the piece as it is.
    static func played(_ stopped: PolkaPieceCard.Stopped?, text: UIText) -> [String] {
        guard let stopped else { return [] }
        var said: [String] = []
        if let percent = stopped.tempoPercent {
            said.append(text.format("polkaLibrary.stopped.percent", String(percent)))
        }
        if stopped.loop { said.append(text["polkaLibrary.stopped.loop"]) }
        if stopped.hands == "left" || stopped.hands == "right" { said.append(text["polkaLibrary.hands." + stopped.hands]) }
        return said
    }

    /// The key and meter for VoiceOver: «предположительно ля минор · 3/8» where the app assumed the key.
    static func spokenKey(entry: LibraryEntry, card: PolkaPieceCard?, text: UIText) -> String {
        guard entry.sources.contains(.notes) else { return text["polkaLibrary.noNotesYet"] }
        guard let card, let line = Self.line(card) else { return "" }
        guard card.keyInferred, let key = card.key else { return line }
        let plain = [key, card.meter].compactMap { $0 }.joined(separator: separator)
        return text.format("polkaLibrary.key.inferred.spoken", plain)
    }
}

/// Words with the ones searched for marked on `band` (canvas B-59: «Вальс» marked in each title found).
enum PolkaLibraryMarked {
    static func attributed(_ words: String, _ marked: [String]) -> AttributedString {
        var shown = AttributedString(words)
        for range in PolkaLibraryList.marks(in: words, marked) {
            if let inShown = Range(range, in: shown) { shown[inShown].backgroundColor = PolkaColor.band }
        }
        return shown
    }
}
