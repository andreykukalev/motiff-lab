import Foundation

/// music-core's answers about the labels of приёмы (decision record 0044; docs/facade-contract.md, «labels»), typed:
/// a piece's labelled places (`labels`, `labels.edit`, `project.labels`) and the catalogue worked out from the
/// library's pieces (`library.labels`, `.search`, `.places`, `.next`). No words and no screen here.

/// A piece's labelled places, each with its bars, the musician's name of the phrase or part it is exactly, and its
/// labels in the order they were put; `state` is what the file keeps, and after an edit `previous` the state before it.
struct PieceLabelsAnswer: Decodable, Equatable, Sendable {
    struct Label: Decodable, Equatable, Sendable {
        let name: String
        let at: String
    }

    struct Place: Decodable, Equatable, Sendable {
        let onset: Int
        let end: Int
        /// Null where the piece's bars are not known (a file whose notes no longer import).
        let firstBar: Int?
        let lastBar: Int?
        /// Where it is, as the screen writes it, «4.3–8», and as VoiceOver says it; nil where the bars are not known.
        var address: String?
        var addressSpoken: String?
        let name: String?
        let labels: [Label]
        let draft: Bool
        /// Where the musician led its sign; nil where the page places it.
        var sign: LabelSign?

        var ticks: Range<Double> { Double(onset)..<Double(end) }
        var names: [String] { labels.map(\.name) }
        /// Its bars; nil where the piece's bars are not known.
        var bars: ClosedRange<Int>? {
            guard let firstBar, let lastBar else { return nil }
            return firstBar...max(lastBar, firstBar)
        }
    }

    var places: [Place] = []

    /// The labelled place with exactly this span; nil for any other.
    func place(at ticks: Range<Double>) -> Place? {
        places.first { $0.ticks == ticks }
    }

    /// The labels of the place with exactly this span; none for any other.
    func names(at place: Range<Double>?) -> [String] {
        guard let place else { return [] }
        return self.place(at: place)?.names ?? []
    }

    /// The answer's places with what the file keeps and, after an edit, kept before it; nil for a refusal.
    static func read(_ answer: String, of call: String) -> (labels: PieceLabelsAnswer, state: [PlaceLabelEntry], previous: [PlaceLabelEntry])? {
        guard let labels = FacadeAnswer.decode(PieceLabelsAnswer.self, answer, of: call), let object = facadeObject(answer) else { return nil }
        return (labels, PlaceLabelEntry.list(object["state"]), PlaceLabelEntry.list(object["previous"]))
    }
}

/// A piece of the library as the catalogue is worked out from it: the app's key of it (its file's path) and the
/// labels its file keeps, or for the piece on the screen the labels it has now.
struct LabelledPiece: Equatable, Sendable {
    let project: String
    let labels: [PlaceLabelEntry]

    var fields: [String: Any] { ["project": project, "labels": labels.map(\.fields)] }
}

/// The labels of the library: each with how many places carry it, the only count (brief 6.8.2 item 10), the one on
/// most places first; and the names last used first.
struct LabelsAnswer: Decodable, Equatable, Sendable {
    struct Label: Decodable, Equatable, Sendable, Identifiable {
        let name: String
        let places: Int

        var id: String { name }
    }

    var labels: [Label] = []
    var recent: [String] = []
}

/// What typing in «Найти или написать свою метку» finds: the labels that hold it, then the name «Создать «…»» offers
/// (nil with nothing typed or where a label of that name is there).
struct LabelSearchAnswer: Decodable, Equatable, Sendable {
    var found: [String] = []
    var create: String?
}

/// A place that carries a label, in one of the library's pieces.
struct LabelPlaceRef: Decodable, Equatable, Hashable, Sendable {
    let project: String
    let onset: Int
    let end: Int
    /// When the label was put there (ISO 8601).
    let at: String

    var ticks: Range<Double> { Double(onset)..<Double(end) }
    /// The place as `library.labels.next` takes it.
    var fields: [String: Any] { ["project": project, "onset": onset, "end": end] }
}

/// The places of one label, in the order asked for.
struct LabelPlacesAnswer: Decodable, Equatable, Sendable {
    /// The label as it is spelled; nil when there is no such label.
    let name: String?
    let places: [LabelPlaceRef]
}

/// «Следующее место с меткой»: the place after the one walked from, and whether it is in another piece; `next` is nil
/// after the last place.
struct LabelNextAnswer: Decodable, Equatable, Sendable {
    struct Next: Decodable, Equatable, Sendable {
        let project: String
        let onset: Int
        let end: Int
        let at: String
        let otherPiece: Bool

        var place: LabelPlaceRef { LabelPlaceRef(project: project, onset: onset, end: end, at: at) }
    }

    let next: Next?
}

/// How a label's places are listed (brief 4.11.11): by the library's pieces and their bars, or by when the label was
/// put, the latest first.
enum LabelOrder: String, Equatable, Sendable, CaseIterable {
    case pieces, date
}
