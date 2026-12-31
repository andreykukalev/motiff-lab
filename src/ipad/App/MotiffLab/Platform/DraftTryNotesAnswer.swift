import Foundation

/// `drafts.tryNotes` (`Facade/DraftTryNotesRequest`): what the musician changed by hand in a row of the draft, note by note. `reason`: why its
/// notes cannot be changed, in words.
struct DraftTryNotesAnswer: Decodable, Equatable, Sendable {
    struct Changed: Decodable, Equatable, Sendable {
        /// What stood there before, in the row's ticks; its name as the score writes it, without the octave.
        struct Was: Codable, Equatable, Sendable {
            let pitch: Int
            let onset: Int
            let length: Int
            let name: String
        }

        /// The note's, as the row's own notes have it.
        let id: String
        /// What its element on the sheet is called after the row's `ids`.
        let element: String
        let removed: Bool
        /// nil for a note put in.
        let was: Was?
    }

    let variant: String
    let reason: String?
    let changed: [Changed]
    /// Whether `drafts.tryNote` takes back the last change, and puts back the one taken back last.
    let undo: Bool
    let redo: Bool
}
