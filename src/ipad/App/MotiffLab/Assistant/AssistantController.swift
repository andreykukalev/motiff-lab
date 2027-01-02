import Foundation

/// The assistant of one open piece (ADR 0045): it makes its parts and wires them, and holds nothing of its own. What is
/// asked and what stands in the way is `desk`'s, the piece's conversations are `conversations`', and what the musician
/// asked to remember is `observationCards`'; the questions the app answers itself are `ready`'s, and which
/// part of the panel is open `tabs`'. Nothing goes without `consent`, one for the app. The drafts of the notes in an answer
/// (`AssistantNoteDrafts`) are made by the screens that show them, which come with stage 6.
@MainActor
final class AssistantController {
    let consent: AssistantConsent
    let conversations: AssistantConversations
    let desk: AssistantDesk
    let ready = AssistantReadyQuestions()
    let tabs: AssistantTabs
    let observationCards: AssistantObservationCards

    init(store: AssistantStore = .standard, consent: AssistantConsent, piece: String? = nil, defaults: UserDefaults = .standard,
         observations: @escaping @MainActor () -> ObservationsRecord = ObservationsRecord.ofThisLibrary) {
        self.consent = consent
        conversations = AssistantConversations(store: store)
        desk = AssistantDesk(consent: consent, conversations: conversations, observations: observations)
        tabs = AssistantTabs(piece: piece, defaults: defaults)
        observationCards = AssistantObservationCards(conversations: conversations, record: observations)
    }

    /// With a consent of its own, over `defaults`.
    convenience init(store: AssistantStore = .standard, defaults: UserDefaults,
                     observations: @escaping @MainActor () -> ObservationsRecord = ObservationsRecord.ofThisLibrary) {
        self.init(store: store, consent: AssistantConsent(defaults: defaults), defaults: defaults, observations: observations)
    }
}
