import Foundation

/// A piece the app carries (v1.17, «Начать с классики», #62): its MusicXML file in the app, its title and composer in both
/// languages, its period and level, and the edition it was made from with its licence. The list is
/// `src/shared/Playback/Starter/StarterLibrary.json`, which music-core's tests open piece by piece (StarterLibraryTests);
/// Für Elise, the example piece, is its first.
struct StarterPiece: Identifiable, Equatable, Decodable, Sendable {
    /// A word in the two languages of the interface.
    struct Words: Equatable, Decodable, Sendable {
        let ru: String
        let en: String

        /// In the interface's language; English for any other.
        func of(_ language: String) -> String { language == "ru" ? ru : en }
    }

    /// The edition the notes were taken from: the Mutopia Project's page of it, its number, the printed edition it is
    /// based on (empty when Mutopia names none), who typeset it, and its licence.
    struct Source: Equatable, Decodable, Sendable {
        let url: URL
        let edition: String
        let basedOn: String
        let typesetBy: String
        let licence: String
        let licenceUrl: URL
    }

    let id: String
    /// The file's name in the app, which a copy's original keeps (`PieceSummary.isCopy`).
    let file: String
    let title: Words
    let composer: Words
    /// The composer's years, «1685–1750».
    let years: String
    /// "baroque", "classical" or "romantic".
    let period: String
    /// "beginner" or "intermediate".
    let level: String
    let source: Source
    /// The file's size in bytes, by which a copy is known (as the example's, E-first-5); nil when the app lacks the file.
    var bytes: Int64?

    private enum CodingKeys: String, CodingKey {
        case id, file, title, composer, years, period, level, source
    }

    /// The file in the app.
    var url: URL? { Bundle.main.url(forResource: file, withExtension: nil) }

    /// The file's bytes; nil when the app lacks it.
    var data: Data? { url.flatMap { try? Data(contentsOf: $0) } }
}

/// The pieces the app carries, in the list's order, Für Elise first: read once from the app.
enum StarterPieces {
    static let all: [StarterPiece] = read(Bundle.main.url(forResource: "StarterLibrary", withExtension: "json").flatMap { try? Data(contentsOf: $0) })

    /// Für Elise, the example piece (`OpenPiece.example`), first on the list.
    static var example: StarterPiece? { all.first { $0.file == OpenPiece.exampleFileName } }

    /// The pieces but the example, which the first-launch page and «Добавить пьесу»'s menu name on their own first.
    static var others: [StarterPiece] { all.filter { $0.file != OpenPiece.exampleFileName } }

    /// The pieces in a list's bytes, each with its file's size where the app has the file; none when the list cannot be read.
    static func read(_ list: Data?) -> [StarterPiece] {
        struct List: Decodable { let pieces: [StarterPiece] }
        guard let list, let pieces = try? JSONDecoder().decode(List.self, from: list).pieces else { return [] }
        return pieces.map { piece in
            var sized = piece
            sized.bytes = piece.url.flatMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }.map { Int64($0) }
            return sized
        }
    }

    /// The project details a copy is added with (v1.17): its title and composer in the interface's language and the tag
    /// «Классика» (`tag`, the interface's word for it, `starter.tag`), as the player could have typed them in its
    /// properties (`project.metadata`).
    static func details(_ piece: StarterPiece, language: String, tag: String) -> [String: Any] {
        ["title": piece.title.of(language), "composer": piece.composer.of(language), "tags": [tag]]
    }
}
