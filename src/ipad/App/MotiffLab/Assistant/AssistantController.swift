import Foundation

/// The assistant of one open piece (ADR 0045): it makes its parts and wires them, and holds nothing of its own. What is
/// asked and what stands in the way is `desk`'s, the piece's conversations are `conversations`'. Nothing goes without
/// `consent`, one for the app. A draft's place (`AssistantDraftTalk`) and the drafts of the notes in an answer
/// (`AssistantNoteDrafts`) are made by the screens that show them, which come with stage 6.
@MainActor
final class AssistantController {
    let consent: AssistantConsent
    let conversations: AssistantConversations
    let desk: AssistantDesk

    init(store: AssistantStore = .standard, consent: AssistantConsent) {
        self.consent = consent
        conversations = AssistantConversations(store: store)
        desk = AssistantDesk(consent: consent, conversations: conversations)
    }

    /// With a consent of its own, over `defaults`.
    convenience init(store: AssistantStore = .standard, defaults: UserDefaults) {
        self.init(store: store, consent: AssistantConsent(defaults: defaults))
    }
}
