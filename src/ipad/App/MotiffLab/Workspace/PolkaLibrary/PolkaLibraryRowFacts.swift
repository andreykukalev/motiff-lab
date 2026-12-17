import SwiftUI

/// What a row says of a piece's music, in words (canvas B-12, B-58, P-05): «ля минор · 3/4», with «♩ = 72» for a recent
/// piece; «нот пока нет» for a piece without notes (brief 4.1.2: the summary is only a piece with notes'); where the
/// musician stopped, «такты 1–16», «такт 33», «начало», a PDF's «страница 3», else «—». Only what music-core worked out
/// (`PolkaPieceCard`) or the device keeps (the PDF's page) is said; nothing is guessed.
enum PolkaLibraryFactsWords {
    static let separator = " · "

    /// «ля минор · 3/4»; nil before the card is read, or when it names neither.
    static func line(_ card: PolkaPieceCard?) -> String? {
        guard let card else { return nil }
        let parts = [card.key, card.meter].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: separator)
    }

    /// Where the musician stopped, in words.
    static func stopped(_ card: PolkaPieceCard?, entry: LibraryEntry, text: UIText, defaults: UserDefaults = .standard) -> String {
        if entry.withoutNotes {
            let page = pageLeft(entry, defaults)
            return page > 0 ? text.format("polkaLibrary.stopped.page", String(page)) : text["polkaLibrary.stopped.none"]
        }
        guard let stopped = card?.stopped else { return text["polkaLibrary.stopped.none"] }
        if stopped.start { return text["polkaLibrary.stopped.start"] }
        return stopped.firstBar == stopped.lastBar
            ? text.format("polkaLibrary.stopped.bar", String(stopped.firstBar))
            : text.format("polkaLibrary.stopped.bars", String(stopped.firstBar), String(stopped.lastBar))
    }

    /// Whether anything is known of where the musician stopped: the page of a piece without notes, else its card's place.
    static func knowsStop(_ card: PolkaPieceCard?, entry: LibraryEntry, defaults: UserDefaults = .standard) -> Bool {
        entry.withoutNotes ? pageLeft(entry, defaults) > 0 : card?.stopped != nil
    }

    /// The page a piece without notes was left on; 0 when none is kept.
    private static func pageLeft(_ entry: LibraryEntry, _ defaults: UserDefaults) -> Int {
        entry.project.map { defaults.integer(forKey: ViewStates.pdfPageKey($0)) } ?? 0
    }

    /// How it was played when the musician stopped («70 % · повтор», «левая рука»; canvas B-12's «Продолжить»): only what
    /// differs from the piece as it is.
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

    /// The key and meter for VoiceOver, the key said to be inferred where it is.
    static func spokenKey(entry: LibraryEntry, card: PolkaPieceCard?, text: UIText) -> String {
        guard entry.sources.contains(.notes) else { return text["polkaLibrary.noNotesYet"] }
        guard let line = Self.line(card) else { return "" }
        return card?.keyInferred == true ? text.format("polkaLibrary.key.inferred.spoken", line) : line
    }
}

/// The key and meter of a row (and the tempo, «♩ = 72», for a recent piece), or «нот пока нет»; a key the app read from the
/// notes is marked with the kit's approximate sign in the app's colour (kit rules, «Правила смысла» 1, 4, 6).
struct PolkaLibraryKeyLine: View {
    let entry: LibraryEntry
    let card: PolkaPieceCard?
    let tempo: Bool
    let text: UIText

    var body: some View {
        if !entry.sources.contains(.notes) {
            Text(text["polkaLibrary.noNotesYet"])
        } else if let line = PolkaLibraryFactsWords.line(card) {
            HStack(spacing: PolkaSpace.xs) {
                if card?.keyInferred == true {
                    PolkaIcon(.approx, size: PolkaMeasure.iconSmall).foregroundStyle(PolkaColor.app)
                }
                Text(verbatim: line) + tempoText
            }
        }
    }

    /// « · ♩ = 72», the note sign in the music face (kit rules, «Шрифты и текст»).
    private var tempoText: Text {
        guard tempo, let bpm = card?.tempo else { return Text(verbatim: "") }
        let music = PolkaTextStyle(family: .music, weight: PolkaType.caption.weight, size: PolkaType.caption.size,
                                   lineHeight: PolkaType.caption.lineHeight, trackingEm: PolkaType.caption.trackingEm, uppercase: false)
        return Text(verbatim: PolkaLibraryFactsWords.separator) + Text(verbatim: "♩").font(music.font)
            + Text(verbatim: text.format("polkaLibrary.tempo", String(bpm)))
    }
}

/// Words with the ones searched for marked on `band` (canvas B-59: «Вальс» marked in each title found).
struct PolkaLibraryMarked: View {
    let words: String
    let marked: [String]

    var body: some View {
        Text(Self.attributed(words, marked))
    }

    static func attributed(_ words: String, _ marked: [String]) -> AttributedString {
        var shown = AttributedString(words)
        for range in PolkaLibraryList.marks(in: words, marked) {
            if let inShown = Range(range, in: shown) { shown[inShown].backgroundColor = PolkaColor.band }
        }
        return shown
    }
}
