import Foundation

/// The `frame` call's answer (decision record 0037; facade contract 17, v1.8 з-5): how the bars of the piece's Notes heard in a
/// recording were written, and what «Опора ▾» and «Размер, темп, затакт» offer, which the facade always writes, also on a
/// piece with no notes yet; a field missing is reported (`FacadeAnswer.decode`). Only music-core's answer: the app shows it
/// in the recording notes' ⓘ and in «Распознать» and works out nothing from it.
struct RecordingFrameAnswer: Decodable, Sendable {
    /// Null for Notes not heard in a recording, and on a piece with no notes yet.
    let frame: Frame?
    /// The Notes that can be the frame, the working ones first (`FrameRequest.Choices`).
    let offered: [Offered]
    /// The metres the player may enter, each with its bar in 16ths.
    let signatures: [Signature]
    /// The keys the musician may name for a stretch of a recording (`recording.bars`).
    let keys: [Key]

    /// Notes of the piece that can be the frame: not a version, not heard in a recording.
    struct Offered: Decodable, Equatable, Identifiable, Sendable {
        let id: String
        let name: String
        let working: Bool
    }

    /// A metre as "entered" takes it ("3/4") and its bar in 16ths, which a pickup entered stays shorter than.
    struct Signature: Decodable, Equatable, Sendable {
        let signature: String
        let sixteenths: Int
    }

    /// A key as "key" takes it, and its name in the player's language.
    struct Key: Codable, Hashable, Sendable {
        let fifths: Int
        let mode: String
        let name: String

        var fields: [String: Any] { ["fifths": fifths, "mode": mode] }
    }

    struct Frame: Decodable, Equatable, Sendable {
        /// The Notes the frame was taken from, as the player knew them; `removed` once they are no longer in the piece.
        struct Reference: Decodable, Equatable, Sendable {
            let id: String?
            let name: String
            let removed: Bool
        }

        /// What the player entered for the recording, each field when entered: "3/4", quarters a minute, the pickup in 16ths.
        struct Entered: Decodable, Equatable, Sendable {
            var signature: String?
            var quarterNotesPerMinute: Int?
            var pickup: Int?
        }

        /// The recording's Notes.
        let id: String
        /// The bars were taken from the piece's Notes.
        let applied: Bool
        let reference: Reference?
        /// The line of honesty («Такты, размер и доли выведены из нот «…»…», with «Опора удалена…»); nil when not applied.
        let line: String?
        /// «Вероятных призвуков: N (серые)»; nil for none.
        let overtones: String?
        /// The grey notes' ids.
        let artefacts: [String]
        /// Why the Notes asked for were not applied («Совпало 18 % нот…»), only in the answer of the call that asked.
        let refused: String?
        let entered: Entered?
    }

    private enum CodingKeys: String, CodingKey { case frame, offered, signatures, keys }

    /// "frame" is written always, null or not: a missing one is a broken answer, as a missing "offered" or "signatures".
    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        frame = try fields.decode(Frame?.self, forKey: .frame)
        offered = try fields.decode([Offered].self, forKey: .offered)
        signatures = try fields.decode([Signature].self, forKey: .signatures)
        keys = try fields.decodeIfPresent([Key].self, forKey: .keys) ?? []
    }
}

/// sources.notes.frame's answer beside the open piece: the frame the recording's notes were written again on.
struct RecordingFrameWritten: Decodable, Sendable {
    let frame: RecordingFrameAnswer.Frame
}
