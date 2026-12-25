import Foundation

/// The lines a piece's notes stand on (`lines`, `lines.set`, decision record 0047): which the musician reads them on, and
/// the first bar of each line and page, which the piece's file keeps from the first time they are laid out.
struct LinesAnswer: Decodable, Equatable, Sendable {
    enum Choice: String, Decodable, Sendable {
        /// «Обычно»: those the app chose, once.
        case usual
        /// «Как в PDF»: the paper's, or those a MusicXML file marks.
        case source
        /// «Как сейчас»: for notes read before the app kept their lines, those they showed when it began to.
        case now
        /// A number of bars in every line.
        case bars
    }

    enum Spacing: String, Decodable, Sendable {
        case even, dense
    }

    /// Whether the notes' own lines are known: `toRead` where an earlier version read the notes without them, `unread`
    /// where the reading does not tell them.
    enum Source: String, Decodable, Sendable {
        case ready, toRead, unread
    }

    /// What the notes' own lines are written in.
    enum Paper: String, Decodable, Sendable {
        case pdf, scan, musicXml
    }

    /// The printed notes' size, in millimetres: how high a staff is and how long a line.
    struct Size: Decodable, Equatable, Sendable {
        let staff: Double
        let line: Double
    }

    /// How many bars the lines of «Обычно» have.
    struct Bars: Decodable, Equatable, Sendable {
        let least: Int
        let most: Int
    }

    var choice: Choice
    /// How many bars each line has, with `bars` alone.
    var barsInLine: Int?
    /// How wide the bars are, nil while it was not chosen for the piece.
    var spacing: Spacing?
    /// The first bar of each line and of each page; empty until they are known.
    var starts: [Int]
    var pages: [Int]
    /// Whether the piece keeps both.
    var settled: Bool
    /// Nil for notes with no lines of their own.
    var source: Source?
    var from: Paper?
    /// Whether «Как сейчас» is offered.
    var now: Bool
    var size: Size?
    var usual: Bars?
    /// The size in per cent a version before 1.28 showed the notes at («Размер нот»), which the lines of `now` stood at.
    var former: Int?
    /// Where each line of the PDF or the scan begins, in ticks, whichever are shown; empty while they are not known.
    var paper: [Double]?
}

extension LinesAnswer {
    /// The lines of the piece of a project file: of the piece `open` in music-core where its notes are shown there, else read
    /// from the file. Nil for one with no notes.
    static func read(_ url: URL, open: Int32?) async -> LinesAnswer? {
        if let open, let lines = await PieceCore(piece: open).lines().value { return lines }
        return await MusicCore.run {
            guard let data = try? Data(contentsOf: url),
                  let piece = (facadeObject(MusicCore.open(fileName: url.lastPathComponent, data: data, request: "{}"))?["piece"] as? NSNumber)?.int32Value,
                  piece > 0 else { return nil }
            defer { MusicCore.close(piece: piece) }
            return PieceCore(piece: piece).linesHere()
        }
    }
}

/// `lines.numbers`: the numbers of bars in a line that are offered, and the first bars of the lines each gives.
struct LinesNumbersAnswer: Decodable, Equatable, Sendable {
    struct Number: Decodable, Equatable, Sendable {
        let barsInLine: Int
        let starts: [Int]
    }

    let numbers: [Number]
}
