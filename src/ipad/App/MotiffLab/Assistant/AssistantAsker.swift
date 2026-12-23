import Foundation

/// One question taken to its answer, the same way for the piece's conversations (`AssistantDesk`) and a draft's place
/// (`AssistantDraftTalk`), in this order (brief 4.14.6): the account's standing (signed in, open for it, Pro, the day's
/// questions), the consent, music-core's context of the question (`assistant.context`, ADR 0045) read anew for it, then
/// the turns. Nothing is sent before all of them say yes. The model's tool calls run here in music-core
/// (`assistant.call`); it keeps no state and joins nothing to a conversation.
@MainActor
struct AssistantAsker {
    let consent: AssistantConsent
    /// Told where the question is, as it goes.
    let step: (AssistantPhase) -> Void
    /// Whether the piece asked about is still open: once it is not, no further turn goes and no tool runs.
    var isOpen: () -> Bool = { true }

    /// The exchange a question makes in `chat`, by `id`: its answer, or why there is none (`note`); with the answer's text
    /// as the next question sends it.
    func exchange(_ question: String, id: String = UUID().uuidString, in chat: AssistantChat, about ask: AssistantAsk) async -> (exchange: AssistantExchange, answer: String?) {
        var exchange = AssistantExchange(id: id, question: question, scope: ask.scope)
        step(.sending)
        defer { step(.idle) }
        switch await answer(question, in: chat, about: ask) {
        case let .answered(answered, text, fallback, reason, extras, context):
            exchange.answer = AssistantChat.pieces(of: text, context: context, results: answered.resultsInQuestion)
            exchange.fallback = fallback
            exchange.reason = reason
            exchange.asks = extras.asks.isEmpty ? nil : extras.asks
            exchange.actions = extras.actions.isEmpty ? nil : extras.actions
            let drafts = AssistantDraftOffer.offers(in: answered)
            exchange.drafts = drafts.isEmpty ? nil : drafts
            let practice = AssistantPracticeOffer.offers(in: answered)
            exchange.practice = practice.isEmpty ? nil : practice
            let proposals = AssistantPlaceProposal.offers(in: answered)
            exchange.proposals = proposals.isEmpty ? nil : proposals
            return (exchange, text)
        case let .unanswered(note):
            exchange.note = note
            return (exchange, nil)
        }
    }

    private enum Answer {
        case answered(AssistantChat, text: String, fallback: Bool, reason: String?, extras: AnswerExtras, context: JSONValue)
        case unanswered(String)
    }

    private func answer(_ question: String, in chat: AssistantChat, about ask: AssistantAsk) async -> Answer {
        let (status, problem) = await ask.relay.status()
        if let note = AssistantStanding.note(status: status, problem: problem) { return .unanswered(note) }
        guard let agreed = await consent.covering() else { return .unanswered(RelayProblem.consent.note) }
        let place = ask.place
        let asked = ask.fields(question)
        guard let context = await Self.context(piece: ask.piece, asked: asked, place: place) else {
            return .unanswered(await Self.contextRefused(piece: ask.piece, asked: asked, place: place))
        }
        let turns = AssistantTurns(
            consent: agreed,
            send: { body in
                guard isOpen() else { return (nil, .closed) }
                // Withdrawn while the model was answering: nothing more goes.
                guard consent.isGiven else { return (nil, .consent) }
                step(.answering)
                return await ask.relay.turn(body)
            },
            run: { [role = chat.role] call in
                guard isOpen() else { return .null }
                step(.lookingUp)
                return await Self.run(call, role: role, asked: asked, place: place, piece: ask.piece)
            }
        )
        switch await turns.ask(question, about: ask.scope, in: chat, context: context, language: ask.language) {
        case let .answered(answered, text, fallback, reason, extras):
            return .answered(answered, text: text, fallback: fallback, reason: reason, extras: extras, context: context)
        case .unanswered(RelayProblem.consent.note) where consent.isGiven:
            // The API asks a consent to another list than this app has: only a newer app can show it.
            return .unanswered("mentor.outdated")
        case .unanswered("mentor.tooLarge") where place != nil:
            // In a draft no fewer bars can be selected.
            return .unanswered("mentor.placeTooLarge")
        case let .unanswered(note):
            return .unanswered(note)
        }
    }

    /// A tool call run on the iPad in music-core, with the turn's role, which music-core checks it against as the relay
    /// does before it runs it: on the piece (`assistant.call`), reading as far as the question `asked` does, or in a draft's
    /// `place` on that place (`drafts.call`); what the tool answered, or a refusal the model reads.
    static func run(_ call: AssistantToolCall, role: String, asked: [String: JSONValue], place: AssistantDraftPlace?, piece: Int32) async -> JSONValue {
        let fields: [String: JSONValue] = ["tool": .string(call.name), "parameters": call.arguments, "role": .string(role)]
        let request = JSONValue.object(fields.merging(place?.fields ?? asked) { $1 }).text
        let name: PieceCore.Call = place == nil ? .assistantCall : .draftsCall
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, request) }
        return AssistantTurns.content(ofFacade: answer, tool: call.name)
    }

    /// What a turn sends as its context (music-core's `assistant.context`): the question `asked` about the piece as it is
    /// now; nil when the selection spans more bars than a question may hold. In a draft's `place` (`drafts.context`, v1.2):
    /// the place's; nil when its base or the variant built from is longer than 32 bars.
    private static func context(piece: Int32, asked: [String: JSONValue], place: AssistantDraftPlace?) async -> JSONValue? {
        let body = JSONValue.object(place?.fields ?? asked).text
        let name: PieceCore.Call = place == nil ? .assistantContext : .draftsContext
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, body) }
        return JSONValue.parse(answer)?["context"]
    }

    /// Why a turn has no context (`context` answered nil): the selection is longer than a question takes, or the piece has no
    /// notes, the only reason for the whole piece; in a draft's place, the place or its variant is longer than 32 bars when
    /// the place is still there (`drafts.techniques` reads it, as music-core refuses only a place it cannot find or one too
    /// long), else the place could not be read.
    private static func contextRefused(piece: Int32, asked: [String: JSONValue], place: AssistantDraftPlace?) async -> String {
        guard let place else { return asked["selection"] == nil ? "mentor.noNotes" : "mentor.tooManyBars" }
        let there = await PieceCore(piece: piece).draftTechniques(draft: place.draft, place: place.place).value != nil
        return there ? "mentor.placeTooLong" : "mentor.placeUnread"
    }
}

/// What a question is asked about: the piece open in music-core, the selection (nil for none), whether the whole piece is
/// asked about, the scope in words, the language, the role and the relay.
struct AssistantAsk {
    var piece: Int32
    var selection: ScoreSelection?
    var wholePiece: Bool
    var scope: String
    var language: String
    /// "mentor", or a draft's place's (`AssistantDraftPlace.roles`).
    var role: String
    var relay: AssistantRelay
    /// The draft's place it is asked about (v1.2); nil for the piece.
    var place: AssistantDraftPlace?

    /// What `question` is asked about, as `assistant.context` and `assistant.call` take it: the selection or the whole piece,
    /// and its words, which may name other places.
    func fields(_ question: String) -> [String: JSONValue] {
        var fields: [String: JSONValue] = ["wholePiece": .bool(wholePiece), "question": .string(question)]
        if let selection, !wholePiece {
            fields["selection"] = .object(["onset": .int(Int(selection.onset.rounded())), "end": .int(Int(selection.end.rounded()))])
        }
        return fields
    }
}
