import SwiftUI

/// What the library says of a piece's music, in words: «≈ ля минор · 3/8 · ♩ = 72» in «Сведения о пьесе», a key the app
/// read from the notes marked «≈» (VoiceOver: «предположительно»); and where the piece was left (kit rules, «Библиотека:
/// плотный список», «Место»; canvas L2-01): a place that is exactly one of the musician's own phrases or parts by their
/// name of it, in their hand, or «Фраза 3», «Часть 2а» without one, any other place «т. 1–16», «т. 33» (for VoiceOver
/// «такты 1–16», «такт 33»), «Начало», a PDF's «стр. 3», a recording's «0:42», and nothing for a piece never opened. Only
/// what music-core worked out (`PolkaPieceCard`) or the device keeps (the PDF's page, the place in a recording) is
/// said; nothing is guessed.
enum PolkaLibraryFactsWords {
    static let separator = " · "
    /// The kit's sign of a key the app assumed («≈ ре минор»).
    static let approx = "≈ "

    /// Where a piece opens, as far as the library knows it.
    enum Place: Equatable {
        /// The address of its resume point, as music-core writes and says it.
        case bars(SaidWords)
        /// The musician's own phrase or part its resume point is exactly: «Фраза 3» or «Часть 2а» (`kind`), their
        /// name of it (nil for none) and its address, which VoiceOver says after it.
        case own(kind: String, name: String?, address: SaidWords)
        /// Another place in words: the piece's start, a PDF's page.
        case at(SaidWords)
        /// A recording's time.
        case recording(String)
        /// Never worked from, or its card not read yet: nothing is shown, no value made up.
        case nowhere // E-polka-library-1
    }

    /// What «Сведения о пьесе» says of the music (Andrei's answer 7 of 21.12: the key, metre and «♩ = 72» of the piece
    /// screen's former top line): «≈ ля минор · 3/8 · ♩ = 72», or with `spoken` the key the app assumed in words; nil
    /// before the card is read and for a piece without notes.
    static func music(_ card: PolkaPieceCard?, spoken: Bool = false, text: UIText) -> String? {
        guard let card else { return nil }
        var key = card.key
        if card.keyInferred { key = key.map { spoken ? text.format("polkaLibrary.key.inferred.spoken", $0) : approx + $0 } }
        let tempo = card.tempo.map { TempoReading.mark(CountedNote.quarter.sign, String($0)) }
        let parts = [key, card.meter, tempo].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// Where the piece was left.
    static func place(_ card: PolkaPieceCard?, entry: LibraryEntry, text: UIText, defaults: UserDefaults = .standard) -> Place {
        let start = Place.at(SaidWords(shown: text["polkaLibrary.stopped.start"], spoken: text["polkaLibrary.stopped.start"]))
        if entry.withoutNotes {
            let page = entry.project.map { defaults.integer(forKey: ViewStates.pdfPageKey($0)) } ?? 0
            guard page > 0 else { return .nowhere }
            return .at(SaidWords(shown: text.format("polkaLibrary.stopped.page", String(page)),
                                 spoken: text.format("polkaLibrary.stopped.page.spoken", String(page))))
        }
        if let recording = entry.recording {
            // Where the recording opens, as this iPad keeps it (E-polka-library-1; Andrei's answer 4 of 18.12).
            let kept = entry.project.flatMap { ViewStates.recordingPlace($0, recording, in: defaults) }
            return kept.map { .recording(SourceLayers.duration($0)) } ?? .nowhere
        }
        guard let stopped = card?.stopped else { return .nowhere }
        if stopped.start { return start }
        guard let phrase = stopped.phrase else { return .bars(stopped.address) }
        return .own(kind: PhrasePlace.kind(number: phrase.number, part: phrase.part, text), name: phrase.name,
                    address: stopped.address)
    }

    /// The place as a row shows it; a musician's own name with a capital, as every place in the column begins.
    static func placeWords(_ place: Place, text: UIText) -> String {
        switch place {
        case .bars(let address): bars(address, text: text)
        case let .own(kind, name, _): name.map { $0.prefix(1).uppercased() + $0.dropFirst() } ?? kind
        case .at(let words): words.shown
        case .recording(let time): time
        case .nowhere: ""
        }
    }

    /// «т. 1–16», «т. 33» (the address of one bar alone, «33.», without its point).
    static func bars(_ address: SaidWords, text: UIText) -> String {
        let shown = address.shown.hasSuffix(".") ? String(address.shown.dropLast()) : address.shown
        return text.format("polkaLibrary.place.bars", shown)
    }

    /// The place for VoiceOver: «место: Фраза 1, тема, такты 1–4»; empty where there is none.
    static func spoken(_ place: Place, text: UIText) -> String {
        let words: String
        switch place {
        case .bars(let address): words = address.spoken
        case let .own(kind, name, address): words = [kind, name, address.spoken].compactMap { $0 }.joined(separator: ", ")
        case .at(let said): words = said.spoken
        case .recording(let time): words = text.format("polkaLibrary.stopped.recording", time)
        case .nowhere: return ""
        }
        return text.format("polkaLibrary.place.line", words)
    }

    /// The place as a row draws it: the musician's name of their phrase or part in their hand and the pencil's colour,
    /// anything else in the row's own.
    static func placeText(_ place: Place, text: UIText) -> Text {
        let words = Text(placeWords(place, text: text))
        if case .own(_, _?, _) = place {
            return words.font(PolkaType.handMark.sized(PolkaLibraryMeasure.placeNameSize).font).foregroundStyle(PolkaColor.pencil)
        }
        return words.font(PolkaType.tempoShare.font)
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
