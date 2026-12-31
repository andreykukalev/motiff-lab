import Foundation

/// A try shown on the draft's sheet and not in the draft (canvas B-50, DR-14): the change `drafts.try` would be asked for. `drafts.lanes`,
/// `drafts.notation` and `drafts.open` take it as "offer" and answer its row; nothing of it is kept until it is put.
struct DraftOffer: Equatable, Sendable {
    /// The variant the offer's row goes by.
    static let row = "offer"

    /// The fields of `drafts.try`, a JSON object.
    let json: String

    /// An accompaniment by the pattern `style` on the chords of what is `written`.
    static func accompaniment(_ style: String, of written: String) -> DraftOffer {
        DraftOffer(json: facadeRequest(["variant": written, "copy": true, "accompaniment": style]))
    }

    /// As a request takes it.
    var foundation: [String: Any] { facadeObject(json) ?? [:] }
}

/// `drafts.accompaniments` (`Facade/DraftAccompanimentRequest`): the patterns a place of the draft can be given an accompaniment by, and the
/// kinds of chord a bar of one can have.
struct DraftAccompanimentsAnswer: Decodable, Equatable, Sendable {
    struct Style: Decodable, Equatable, Sendable, Identifiable {
        /// A bar of the pattern on a C major chord, for its picture.
        struct Bar: Decodable, Equatable, Sendable {
            let length: Int
            /// Each note's onset, length and pitch.
            let notes: [[Int]]
        }

        /// As `drafts.try` takes it.
        let style: String
        let title: String
        let meter: [Int]
        /// It goes in the place's own meter.
        let own: Bool
        let bar: Bar

        var id: String { style }
    }

    struct Quality: Decodable, Equatable, Sendable {
        /// As `drafts.try` takes it.
        let quality: String
        let title: String
        /// What the chord's symbol has after its root.
        let suffix: String
    }

    /// Why no accompaniment can be put here, in words; nil when one can.
    let reason: String?
    let styles: [Style]
    let qualities: [Quality]
}
