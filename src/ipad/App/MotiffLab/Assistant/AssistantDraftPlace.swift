import Foundation

/// The place of a draft a question is about (v1.2, ADR 0034 section 6, the plan's answer 7; the drafts spec «Ассистент»,
/// «Порядок работы» step 8): the draft and the place as music-core names them, and the place's label («① Ноты 1–4»). A
/// turn about it sends music-core's `drafts.context` (the notes of the place's base and of the variant it is built from, at
/// most 32 bars each, its meter and key, its приёмы and seams) and runs the model's tools by `drafts.call`, after the
/// assistant's one consent (`AssistantConsent`).
struct AssistantDraftPlace: Equatable, Sendable {
    let draft: String
    let place: String
    /// The try the question is about; nil: music-core takes the place's first.
    let variant: String?
    let label: String
    /// The variants a question there reads, the base and the one built from (v1.4): another base, or that variant moved
    /// out, is another place to the assistant, so no conversation or proposal of the place as it was stays. Empty in a
    /// bridge place, whose base the chooser's own step changes.
    var basis: [String] = []

    /// The place in a request of the draft's calls.
    var fields: [String: JSONValue] {
        let fields: [String: JSONValue] = ["draft": .string(draft), "place": .string(place)]
        return variant.map { fields.merging(["variant": .string($0)]) { $1 } } ?? fields
    }
}

/// A step the assistant proposes in a draft's place (music-core's DraftProposal, the one entry of a draft tool's "drafts"):
/// what it would take, in the engine's words, and the call that made it. Nothing is applied: «▶ После» opens the draft as
/// it would leave it (`drafts.proposal`), and only the player's «Принять» has music-core make the same call again on the
/// draft as it is then and keep what it proposes (`drafts.accept`), undone as any step of the draft; «Отказаться» only
/// says so. The model chose the call; the notes are music-core's.
struct AssistantPlaceProposal: Codable, Equatable, Sendable, Identifiable {
    var id: String
    var tool: String
    var parameters: JSONValue
    var draft: String
    var place: String
    var title: String?
    /// What it takes, written by the engine.
    var explanation: String
    /// What `drafts.try` puts it by, and `drafts.lanes` shows it by before (build 1.37); nil for a step of an earlier version.
    var offer: JSONValue?
    /// It changes the draft's places (a bridge put before the place), not only the place's steps.
    var structure: Bool
    var state = AssistantDraftOffer.Decision.proposed
    /// Why «Принять» did not take it, in music-core's words (empty when it gave none); nil otherwise.
    var problem: String?

    /// The steps the question's tool calls proposed in a draft's place, in the order the calls came; a draft of the notes
    /// (`AssistantDraftOffer`) is none of them.
    static func offers(in chat: AssistantChat) -> [AssistantPlaceProposal] {
        chat.proposedInQuestion.compactMap { proposed in
            let entry = proposed.draft
            guard let draft = entry["draft"]?.string, let place = entry["place"]?.string else { return nil }
            return AssistantPlaceProposal(
                id: UUID().uuidString, tool: proposed.call.name, parameters: proposed.call.arguments, draft: draft, place: place,
                title: entry["title"]?.string, explanation: entry["explanation"]?.string ?? "", offer: entry["offer"],
                structure: entry["structure"]?.isTrue ?? false
            )
        }
    }

    /// The fields of `drafts.proposal` and `drafts.accept` that make its call again: the draft, the place, the tool and its
    /// parameters.
    var callFields: [String: Any] {
        ["draft": draft, "place": place, "tool": tool, "parameters": parameters.foundation]
    }

    /// It as the draft's sheet shows it before it is put.
    var shown: DraftOffer? {
        guard let offer, case .object = offer else { return nil }
        return DraftOffer(json: offer.text)
    }

    /// Its words in a toast: its title, else what it takes.
    var words: String { title ?? explanation }
}
