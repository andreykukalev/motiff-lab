import Foundation

/// Notes removed from the piece and kept for their return, in "removedNotes" of the sources' answer (`RemovedNotesRequest.List`).
struct RemovedNotesAnswer: Decodable, Sendable {
    let id: String
    let name: String?
    let op: String
    let original: String?
    /// ISO 8601.
    let at: String

    private enum CodingKeys: String, CodingKey { case id, name, op, original, at }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        id = try fields.decode(String.self, forKey: .id)
        name = try fields.decodeNullable(String.self, forKey: .name)
        op = try fields.decode(String.self, forKey: .op)
        original = try fields.decodeNullable(String.self, forKey: .original)
        at = try fields.decode(String.self, forKey: .at)
    }
}

/// `sources.notes.removing` (`RemovedNotesRequest.Removing`): what removing notes would leave and take away.
struct NotesRemovingAnswer: Decodable, Equatable, Sendable {
    struct Stays: Decodable, Equatable, Sendable {
        /// The PDF's, or how many photos; null when not known.
        let pages: Int?
        /// Strokes and bookmarks on them.
        let pageMarks: Int
        let phrases: Int
        let recordings: Int
    }

    struct Goes: Decodable, Equatable, Sendable {
        let fingers: Int
        let marginNotes: Int
        /// Strokes and highlights in the notes.
        let drawn: Int
        let corrections: Int
        /// The names of those shown no longer.
        let drafts: [String]
    }

    let stays: Stays
    let goes: Goes
}
