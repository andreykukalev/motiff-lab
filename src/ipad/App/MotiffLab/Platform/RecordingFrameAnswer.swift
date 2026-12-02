import Foundation

/// How the bars of the piece's Notes heard in a recording were written (decision record 0037; facade contract 17, v1.8 з-5):
/// the "frame" of the `frame` call, also answered by sources.notes.frame (beside the open piece) and sources.notes.hear
/// (beside the sources). Only music-core's answer: the app shows it in the recording notes' ⓘ and in «Распознать» and works
/// out nothing from it.
struct RecordingFrameAnswer: Decodable, Sendable {
    /// Null for Notes not heard in a recording.
    let frame: Frame?
    /// The `frame` call's, always, also before any Notes are heard (`FrameRequest.Choices`): the Notes that can be the frame,
    /// the working ones first («Опора ▾»); none in sources.notes.frame's answer, which has no such field.
    let offered: [Offered]
    /// The `frame` call's, always: the metres the player may enter ("3/4"), as "entered" takes them; none in
    /// sources.notes.frame's answer.
    let signatures: [String]

    /// Notes of the piece that can be the frame: not a version, not heard in a recording.
    struct Offered: Decodable, Equatable, Identifiable, Sendable {
        let id: String
        let name: String
        let working: Bool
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

    private enum CodingKeys: String, CodingKey { case frame, offered, signatures }

    init(from decoder: Decoder) throws {
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        frame = try fields.decodeIfPresent(Frame.self, forKey: .frame)
        offered = try fields.decodeIfPresent([Offered].self, forKey: .offered) ?? []
        signatures = try fields.decodeIfPresent([String].self, forKey: .signatures) ?? []
    }
}
