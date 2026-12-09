import Foundation

/// The path memory (`path`, `path.step`, v1.16, decision record 0040, project file 22, «Сам» 23; `OpenPiece.Path`): the
/// places the player worked at, in time order, each with the doors passed there ("listen", "tryFirst", "howToPlay",
/// "understand", "own", "next"), the one passed last, the first not passed, and its name by its role in the form, music-core's («Середина раздела
/// A», short «середина A»; without a form, its bars); and the place passed last. The answer's bars are not read here.
struct PathAnswer: Decodable, Equatable, Sendable {
    struct Place: Decodable, Equatable, Sendable {
        let onset: Double
        let end: Double
        let doors: [String]
        let last: String
        /// The first door not passed here; nil when every one was.
        let next: String?
        let name: String
        /// The name said after other words («середина раздела A»), as VoiceOver reads «Продолжить · …».
        let nameInLine: String
        let short: String

        var span: Range<Double> { onset..<end }
    }

    let places: [Place]
    /// The index in `places` of the place passed last; nil for none.
    let latest: Int?
    /// Whether «Сам» was passed at some place of the piece (v1.18, `PathMemory.Tried`): music-core's rule, which `next`
    /// follows.
    let tried: Bool

    /// The place passed last; nil before any.
    var latestPlace: Place? {
        latest.flatMap { places.indices.contains($0) ? places[$0] : nil }
    }
}
