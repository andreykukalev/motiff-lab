import Foundation

/// What the «В черновик» sheet chooses for a fragment (v1.1, ADR 0034 section 3; spec «Экран (iPad)»): what is taken (all,
/// a hand, or the melody where music-core offers it), the draft it goes into (a new one, or one of the piece's) and how:
/// as a variant of a place (where it is the same music offered first, with how much), as a new place at the end, or on
/// the shelf. A new draft takes it as its first place. Since v1.2 (collage, the plan's answer 5) it can go into a draft of
/// another piece, at the end or on the shelf. Nothing is merged by itself: «Добавить» sends exactly this.
struct DraftChoice: Equatable, Sendable {
    enum Into: Equatable, Sendable {
        case new
        case draft(String)
        case elsewhere(Elsewhere)

        /// The other piece's draft, for one there.
        var elsewhere: Elsewhere? {
            if case .elsewhere(let other) = self { return other }
            return nil
        }
    }

    /// A draft of another piece (`OtherPieceDrafts`): its project file, its id and name, and the piece's title.
    struct Elsewhere: Equatable, Sendable {
        let file: URL
        let draft: String
        let name: String
        let piece: String
    }

    enum Drop: String, Sendable {
        case variant, place, shelf
    }

    /// One way a fragment goes into a draft: a variant of `place` (its label, and how much is the same music where it is),
    /// a new place at the end, or the shelf.
    struct Way: Equatable, Sendable {
        var drop: Drop
        var place: String?
        var label: String?
        var percent: Int?
    }

    /// "all", "right", "left" or "melody", among what the sheet offers.
    var part: String
    var into: Into
    var way: Way

    /// The ways `draft` offers: a variant of each of its places, first those where the fragment is the same music with how
    /// much (the place music-core suggests first of all), then the others in order, then a new place at the end, then the
    /// shelf; a new draft (nil) only its first place.
    static func ways(_ draft: DraftSheetAnswer.Draft?) -> [Way] {
        guard let draft else { return [Way(drop: .place)] }
        let same = draft.places.filter(\.sameMusic)
        let ordered = same.filter { $0.id == draft.suggested } + same.filter { $0.id != draft.suggested }
        let variants = ordered.map { Way(drop: .variant, place: $0.id, label: $0.label, percent: $0.percent) }
            + draft.places.filter { !$0.sameMusic }.map { Way(drop: .variant, place: $0.id, label: $0.label) }
        return variants + [Way(drop: .place), Way(drop: .shelf)]
    }

    /// The ways a fragment goes `into` that draft: as `ways(_:)` for one of this piece's, and into another piece's draft
    /// only a new place at the end or the shelf (the plan's answer 5).
    static func ways(_ into: Into, in sheet: DraftSheetAnswer) -> [Way] {
        into.elsewhere == nil ? ways(draft(into, in: sheet)) : [Way(drop: .place), Way(drop: .shelf)]
    }

    /// The way offered first among `ways`: a variant of the place where the fragment is the same music, else a new place
    /// at the end.
    static func firstWay(_ ways: [Way]) -> Way {
        ways.first { $0.percent != nil } ?? Way(drop: .place)
    }

    /// What the sheet offers first for `part`: `into` when given (the player's draft, another piece's, or a new one) and still
    /// there, else the draft where the fragment is the same music, else a new one (v1.14, the lead's decision 2: the sheet
    /// is a new draft by default, the same music still first); and that draft's `firstWay`.
    static func first(_ sheet: DraftSheetAnswer, part: String, into given: Into? = nil) -> DraftChoice {
        let chosen = given.flatMap { into -> Into? in
            guard case .draft(let id) = into else { return into }
            return sheet.drafts.contains { $0.id == id } ? into : nil
        }
        let into = chosen ?? sheet.suggested.map { Into.draft($0.draft) } ?? .new
        return DraftChoice(part: part, into: into, way: firstWay(ways(into, in: sheet)))
    }

    /// The sheet's draft for `into`; nil for a new one.
    static func draft(_ into: Into, in sheet: DraftSheetAnswer) -> DraftSheetAnswer.Draft? {
        guard case .draft(let id) = into else { return nil }
        return sheet.drafts.first { $0.id == id }
    }

    /// The fields of `drafts.add` for the fragment `span` (in the ticks of the notes it is selected in) at `now`; for another
    /// piece's draft, its project file goes with them as "file" (`SourcesController.addToDraft`).
    func fields(span: Range<Double>, now: String) -> [String: Any] {
        var fields: [String: Any] = ["span": ["onset": Int(span.lowerBound), "end": Int(span.upperBound)], "part": part, "drop": way.drop.rawValue, "now": now]
        if case .draft(let id) = into { fields["draft"] = id }
        if let other = into.elsewhere { fields["draft"] = other.draft }
        if let place = way.place { fields["place"] = place }
        return fields
    }
}

/// A fragment just added to another piece's draft `draft`, each add with its own id, so its toast stays its while.
struct DraftAddedElsewhere: Identifiable, Equatable {
    let id = UUID()
    let draft: DraftChoice.Elsewhere
}
