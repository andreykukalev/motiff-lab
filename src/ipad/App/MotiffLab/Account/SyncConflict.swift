import Foundation

/// A piece a sync pass resolved with a conflict (v1.6 c-17b): what both devices changed differently, by where in the
/// project file music-core says it is (the "in" of `project.resolve`'s "conflicts"), and the previous copy that keeps the
/// other device's. Only what the library tells the player, by kind; the merge itself is
/// music-core's (`ProjectMerge`).
struct SyncConflict: Equatable, Sendable {
    /// The piece's title, as the library shows it.
    let title: String
    /// The title of the previous copy kept beside.
    let copyTitle: String
    /// Where music-core found the conflicts: "workspace.observations", "notes.edits", "originals.marks.ink",
    /// "originals.segments", "originals.sound.speedPercent", ….
    let places: [String]

    /// What the player calls a place in the file; the interface names each.
    enum Kind: CaseIterable, Sendable {
        case ideas, motifs, drafts, resumePoints, bookmarks, marks, phrases, notes, segments, recordingSound, details, other
    }

    /// The kinds of the places, each once, in the order the library names them.
    var kinds: [Kind] {
        let found = Set(places.map { Self.kind($0) })
        return Kind.allCases.filter { found.contains($0) }
    }

    /// Each kind by the first of its path's starts that matches, in this order (bookmarks on a PDF's pages before the
    /// marks there, a Notes' marks before the Notes; a recording's saved segments and marks, and how it sounds, 0042,
    /// decision 10); a place no start names, such as a field a later build added, is
    /// `other`. The starts are path segments, as the core's "in" joins them with dots.
    private static let starts: [(kind: Kind, starts: [[String]])] = [
        (.ideas, [["workspace", "observations"]]),
        (.motifs, [["workspace", "motifs"], ["workspace", "variations"]]),
        (.drafts, [["workspace", "drafts"], ["workspace", "tries"]]),
        (.resumePoints, [["workspace", "resumePoints"]]),
        (.bookmarks, [["workspace", "bookmarks"], ["originals", "marks", "bookmarks"]]),
        (.marks, [["workspace", "marks"], ["originals", "marks"], ["notes", "marks"]]),
        (.phrases, [["workspace", "phrases"]]),
        (.notes, [["notes"]]),
        (.segments, [["originals", "segments"]]),
        (.recordingSound, [["originals", "sound"]]),
        (.details, [["workspace", "metadata"], ["workspace", "settings"], ["workspace", "tempo"], ["workspace", "assembly"], ["workspace", "hiddenViews"]]),
        (.other, []),
    ]

    static func kind(_ place: String) -> Kind {
        let path = place.split(separator: ".").map(String.init)
        return starts.first { kind in kind.starts.contains { path.starts(with: $0) } }?.kind ?? .other
    }
}
