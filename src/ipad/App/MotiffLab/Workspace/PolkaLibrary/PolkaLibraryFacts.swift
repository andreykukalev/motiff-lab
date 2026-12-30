import Foundation

/// What a piece's line in the library says of its music (brief 4.1.2, 6.8.2 item 1; canvas B-12, B-58, B-99, P-05): the
/// key it starts in (marked when the app read it from the notes), its meter, its usual tempo and where the musician stopped,
/// as music-core works them out from its notes and its resume point (`project.card`), never saved. A piece without notes has
/// none of them. No words here: the row says them.
struct PolkaPieceCard: Equatable, Sendable {
    /// The resume point worked from last: its address («0.3–4.2», said in words) and whether it is at the very start.
    struct Stopped: Equatable, Sendable {
        let address: SaidWords
        let start: Bool
        /// The musician's own phrase or part the place stopped at is exactly; nil for any other place.
        var phrase: Phrase?
    }

    /// One of the musician's own phrases, or a part of it, as the card knows it: «3», a part's «2а», and the
    /// musician's name of it, nil for none.
    struct Phrase: Equatable, Sendable {
        let number: String
        let part: Bool
        var name: String?
    }

    var key: String?
    var keyInferred = false
    var meter: String?
    var tempo: Int?
    var stopped: Stopped?

    /// The card in a `project.card` answer; nil for a refusal.
    init?(answer: String) {
        guard let card = facadeObject(answer)?["card"] as? [String: Any] else { return nil }
        let key = card["key"] as? [String: Any]
        self.key = key?["name"] as? String
        keyInferred = key?["inferred"] as? Bool ?? false
        meter = card["meter"] as? String
        tempo = (card["tempo"] as? NSNumber)?.intValue
        if let stopped = card["stopped"] as? [String: Any],
           let shown = stopped["address"] as? String, let spoken = stopped["addressSpoken"] as? String {
            self.stopped = Stopped(address: SaidWords(shown: shown, spoken: spoken), start: stopped["start"] as? Bool ?? false,
                                   phrase: Phrase(stopped["phrase"] as? [String: Any]))
        }
    }

    /// The card of a project file's bytes, music-core naming the key in `language`.
    static func read(project data: Data, language: String) async -> PolkaPieceCard? {
        guard let file = String(data: data, encoding: .utf8) else { return nil }
        let request = facadeRequest(["file": file, "language": language])
        let answer = await MusicCore.run { PieceCore.sendWithoutPiece(.projectCard, request) }
        return PolkaPieceCard(answer: answer)
    }
}

extension PolkaPieceCard.Phrase {
    /// The "phrase" of a card's "stopped"; nil where it has none.
    init?(_ answered: [String: Any]?) {
        guard let answered, let number = (answered["number"] as? NSNumber)?.intValue else { return nil }
        let letter = answered["letter"] as? String
        self.init(number: String(number) + (letter ?? ""), part: letter != nil,
                  name: (answered["name"] as? String).flatMap { $0.isEmpty ? nil : $0 })
    }
}

/// The cards of the library's lines, read as each line comes into view (the list is lazy: a library of hundreds asks only
/// for the lines shown), off the main thread, and kept while the file's date and size are the same: a piece saved again
/// (its resume point moved) is read again, its details written in place (which keep the date) need not be.
/// The root owns it, so the cards outlive a piece opened and closed.
@MainActor
final class PolkaLibraryFacts: ObservableObject {
    @Published private(set) var cards: [URL: PolkaPieceCard] = [:]

    private let language: String
    /// The date and size each card was read at, the files being read now, and those asked for again meanwhile.
    private var readAt: [URL: String] = [:]
    private var reading: Set<URL> = []
    private var askedAgain: Set<URL> = []

    init(language: String) {
        self.language = language
    }

    /// The card of the project file at `url`, read unless it is known for the file as it is now (a line's `.task`; a line
    /// gone out of view before its turn cancels it; the piece screen as it has written the file it leaves). Asked for
    /// while it is being read, it is read once more after: the file may have been written under the read.
    func want(_ url: URL) async {
        guard !reading.contains(url) else {
            askedAgain.insert(url)
            return
        }
        reading.insert(url)
        defer { reading.remove(url) }
        repeat {
            askedAgain.remove(url)
            await read(url)
        } while askedAgain.contains(url) && !Task.isCancelled
    }

    private func read(_ url: URL) async {
        let language = language
        let known = readAt[url]
        let file = await Task.detached(priority: .utility) { () -> (stamp: String, data: Data)? in
            // FileManager, not `url.resourceValues`: a URL keeps the values it read first, so a file written since would
            // look known (the 1.22 check's B1, as RecordingLevelsCache found for recordings).
            let values = try? FileManager.default.attributesOfItem(atPath: url.path)
            let date = (values?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
            let stamp = "\(date):\((values?[.size] as? NSNumber)?.intValue ?? 0)"
            guard stamp != known, let data = try? Data(contentsOf: url) else { return nil }
            return (stamp: stamp, data: data)
        }.value
        guard let file, !Task.isCancelled else { return }
        guard let card = await PolkaPieceCard.read(project: file.data, language: language) else { return }
        cards[url] = card
        readAt[url] = file.stamp
    }
}
