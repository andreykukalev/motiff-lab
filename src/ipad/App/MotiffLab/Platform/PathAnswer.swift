import Foundation

/// The path memory (`path`, `path.step`, v1.16, decision record 0040, project file 22, «Сам» 23; `OpenPiece.Path`): the
/// places the player worked at, in time order, each with the doors passed there ("listen", "tryFirst", and the four
/// older versions passed: "howToPlay", "understand", "own", "next"), when one was last passed and its bars. Version
/// 2.0 reads it for the trace of the musician's work (PolkaWorkTrace) and passes "listen" and "tryFirst"; no next door
/// is advised (brief 4.3.17). What else the answer holds (the places' names by the form, the latest) is not read here.
struct PathAnswer: Decodable, Equatable, Sendable {
    struct Place: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let doors: [String]
        /// When a door was last passed here, as music-core writes a time (`VersionEntry.date` reads it).
        let at: String
        let firstBar: Int
        let lastBar: Int

        var span: Range<Double> { onset..<end }
    }

    let places: [Place]
}
