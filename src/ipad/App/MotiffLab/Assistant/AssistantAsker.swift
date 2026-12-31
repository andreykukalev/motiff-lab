import Foundation

/// One question of the piece's conversations (`AssistantDesk`) taken to its answer, about the piece or a draft's place, in this order (brief 4.14.6): the account's standing (signed in, open for it, Pro, the day's
/// questions), the consent, music-core's context of the question (`assistant.context`, ADR 0045) read anew for it, then
/// the turns. Nothing is sent before all of them say yes. The model's tool calls run here in music-core
/// (`assistant.call`), and what they ask of the app is done by the piece (`AssistantAsk.acts`); it keeps no state and joins
/// nothing to a conversation.
@MainActor
struct AssistantAsker {
    let consent: AssistantConsent
    /// Told where the question is, as it goes.
    let step: (AssistantPhase) -> Void
    /// The musician's own observations, read anew for each question.
    var observations: @MainActor () -> ObservationsRecord = ObservationsRecord.ofThisLibrary
    /// Told the exchange each time the app did something for it or more of its answer is ready, with that answer's text as
    /// the next question sends it.
    var grown: (AssistantExchange, String) -> Void = { _, _ in }

    /// The exchange a question makes in `chat`, by `id`: its answer and the drafts its tool calls made, or why there is
    /// none or no more of it (`note`), and what the app did for it (`done`); with the answer's text as the next question
    /// sends it. A question the app did something for is answered by that, whatever came after: asked again, it would do it
    /// twice. Its task cancelled, no further turn goes, no tool runs, and the model's request is stopped with the connection.
    func exchange(_ question: String, id: String = UUID().uuidString, in chat: AssistantChat, about ask: AssistantAsk) async -> (exchange: AssistantExchange, answer: String?) {
        var exchange = AssistantExchange(id: id, question: question, scope: ask.scope)
        var shown: (chat: AssistantChat, written: AssistantWritten)?
        // In a draft, how far the model's bars are from those over the notes.
        var shift = 0
        step(.sending)
        defer { step(.idle) }
        // What the app did is told as an answer is: from then on the question is no longer to be asked again.
        let tell = {
            if let shown {
                grown(Self.growing(exchange, shown.written.answer.seen(by: shift), in: shown.chat), shown.written.text)
            } else if ask.acts?.did(for: id) == true {
                grown(exchange, AssistantAnswer.doneText)
            }
        }
        let outcome = await answer(question, id: id, in: chat, about: ask, acted: { words in
            if let words, exchange.observations?.contains(where: { $0.text == words }) != true {
                exchange.observations = (exchange.observations ?? []) + [AssistantObservationOffer(id: UUID().uuidString, text: words)]
            }
            exchange.done = ask.acts?.told(for: id)
            tell()
        }, sent: { context in
            exchange.named = Self.named(in: context)
            shift = AssistantAnswer.shift(in: context)
        }, grown: { chat, ready in
            shown = (chat, ready)
            tell()
        })
        switch outcome {
        case let .answered(answered, reply):
            return (Self.ended(exchange, reply.seen(by: shift), in: answered), answered.history.last?.text)
        case let .brokenOff(answered, reply, note):
            exchange = Self.ended(exchange, reply.seen(by: shift), in: answered)
            exchange.note = note
            return (exchange, answered.history.last?.text)
        case let .unanswered(note):
            exchange.note = note
            guard ask.acts?.did(for: id) == true else {
                exchange.done = nil
                return (exchange, nil)
            }
            return (exchange, AssistantAnswer.doneText)
        }
    }

    /// `exchange` with what is ready of its answer, and the drafts among the tool calls of `chat` that it compares.
    private static func growing(_ exchange: AssistantExchange, _ reply: AssistantAnswer, in chat: AssistantChat) -> AssistantExchange {
        var exchange = exchange
        exchange.reply = reply
        let heard = AssistantComparedDraft.of(reply, in: chat)
        exchange.compared = heard.isEmpty ? nil : heard
        return exchange
    }

    /// The same once nothing more comes, with the drafts and the steps its tool calls propose.
    private static func ended(_ exchange: AssistantExchange, _ reply: AssistantAnswer, in chat: AssistantChat) -> AssistantExchange {
        var exchange = growing(exchange, reply, in: chat)
        let drafts = AssistantDraftOffer.offers(in: chat, compared: reply.compared)
        exchange.drafts = drafts.isEmpty ? nil : drafts
        let proposals = AssistantPlaceProposal.offers(in: chat)
        exchange.proposals = proposals.isEmpty ? nil : proposals
        return exchange
    }

    /// `acted` is told of each call that did something for the musician, with the words it put on a card for them, if any; `sent`,
    /// of the context the question goes with.
    private func answer(_ question: String, id: String, in chat: AssistantChat, about ask: AssistantAsk, acted: @escaping (String?) -> Void,
                        sent: (JSONValue) -> Void, grown: @escaping (AssistantChat, AssistantWritten) async -> Void) async -> AssistantTurns.Outcome {
        let (status, problem) = await ask.relay.status()
        if let note = AssistantStanding.note(status: status, problem: problem) { return .unanswered(note) }
        let source = ask.relay.model.source
        guard let agreed = await consent.covering(source) else { return .unanswered(RelayProblem.consent.note) }
        let place = ask.place
        let asked = ask.fields(question)
        guard let context = await Self.context(piece: ask.piece, asked: asked, place: place, observations: observations().text) else {
            return .unanswered(await Self.contextRefused(ask))
        }
        sent(context)
        // Only the device reads the question before this one: a mark's place may be named there.
        let before = chat.history.last { $0.kind == .question }?.text
        let calling = before.map { asked.merging(["before": .string($0)]) { $1 } } ?? asked
        let turns = AssistantTurns(
            consent: agreed,
            send: { body, ready in
                guard !Task.isCancelled else { return (nil, .closed) }
                // Withdrawn while the model was answering: nothing more goes, whichever model is chosen by now.
                guard consent.stands(agreed, for: source) else { return (nil, .consent) }
                step(.answering)
                return await ask.relay.turn(body, ready: ready)
            },
            run: { call in
                guard !Task.isCancelled else { return .null }
                step(.lookingUp)
                let answered = await Self.run(call, asked: calling, place: place, piece: ask.piece)
                if let words = AssistantObservationOffer.words(in: answered) { acted(words) }
                guard let act = AssistantActCall(answered) else { return answered }
                guard !Task.isCancelled, let acts = ask.acts else { return act.result(done: false, language: ask.language) }
                // In a task of its own: begun, it goes to its end though the question is stopped, or it would call a failure what it did.
                let done = await Task { await acts.act(act.tool, act.action, for: id) }.value
                acted(nil)
                let now = done && act.changes != nil ? await Self.context(piece: ask.piece, asked: asked, place: place, observations: observations().text) : nil
                return act.result(done: done, context: now, language: ask.language)
            },
            grown: grown
        )
        let outcome = await turns.ask(question, about: ask.scope, in: chat, context: context, language: ask.language)
        switch outcome {
        case .unanswered(RelayProblem.consent.note) where consent.stands(agreed, for: source):
            // The API asks a consent to another list than this app has: only a newer app can show it.
            return .unanswered("mentor.outdated")
        case .unanswered("mentor.tooLarge"):
            return .unanswered(Self.tooLarge(ask))
        default:
            return outcome
        }
    }

    /// A tool call run on the iPad in music-core: on the piece (`assistant.call`), reading as far as the question `asked`
    /// does, or in a draft's `place` on that place (`drafts.call`); what the tool answered, or a refusal the model reads.
    static func run(_ call: AssistantToolCall, asked: [String: JSONValue], place: AssistantDraftPlace?, piece: Int32) async -> JSONValue {
        let fields: [String: JSONValue] = ["tool": .string(call.name), "parameters": call.arguments]
        let request = JSONValue.object(fields.merging(place?.fields ?? asked) { $1 }).text
        let name: PieceCore.Call = place == nil ? .assistantCall : .draftsCall
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, request) }
        return AssistantTurns.content(ofFacade: answer, tool: call.name)
    }

    /// What a turn sends as its context (music-core's `assistant.context`): the question `asked` about the piece as it is
    /// now, with the musician's `observations`; nil when a place it is about is no longer in the notes. In a
    /// draft's `place` (`drafts.context`, v1.2): the place's; nil when its base or the variant built from is longer than
    /// 32 bars.
    static func context(piece: Int32, asked: [String: JSONValue], place: AssistantDraftPlace?, observations: String? = nil) async -> JSONValue? {
        var fields = place?.fields ?? asked
        fields["observations"] = observations.map(JSONValue.string)
        let body = JSONValue.object(fields).text
        let name: PieceCore.Call = place == nil ? .assistantContext : .draftsContext
        let answer = await MusicCore.run { PieceCore(piece: piece).send(name, body) }
        return JSONValue.parse(answer)?["context"]
    }

    /// The other bars the question names in its words, as the context sends them (`question.notes`); nil for none, or
    /// where they are too long for their notes to go.
    static func named(in context: JSONValue) -> [ClosedRange<Int>]? {
        let part = context["layers"]?["notes"]?.items.first { $0["part"]?.string == "question.notes" }
        let bars = part?["items"]?.items.filter { $0["tooLong"]?.isTrue != true }.compactMap { $0["bars"]?.bars } ?? []
        return bars.isEmpty ? nil : bars
    }

    /// What is more than one question takes, said before anything goes: the app never cuts it. In a draft no fewer bars can be
    /// selected.
    static func tooLarge(_ ask: AssistantAsk) -> String {
        if ask.place != nil { return "mentor.placeTooLarge" }
        return ask.places.isEmpty ? "mentor.pieceTooLarge" : ask.places.count > 1 ? "mentor.placesTooLarge" : "mentor.tooLarge"
    }

    /// Why a turn has no context (`context` answered nil): the piece has no notes, the only reason for the whole piece, or a
    /// place is no longer in them; in a draft's place, the place or its variant is longer than 32 bars when
    /// the place is still there (`drafts.techniques` reads it, as music-core refuses only a place it cannot find or one too
    /// long), else the place could not be read.
    private static func contextRefused(_ ask: AssistantAsk) async -> String {
        guard let place = ask.place else { return ask.places.isEmpty ? "mentor.noNotes" : "mentor.placeGone" }
        let there = await PieceCore(piece: ask.piece).draftTechniques(draft: place.draft, place: place.place).value != nil
        return there ? "mentor.placeTooLong" : "mentor.placeUnread"
    }
}

/// What a question is asked about: the piece open in music-core, the places in its ticks (none: the whole piece), the same in
/// words (`scope`), the language and the relay.
struct AssistantAsk {
    var piece: Int32
    var places: [Range<Double>] = []
    var scope: String
    var language: String
    var relay: AssistantRelay
    /// The draft's place it is asked about (v1.2); nil for the piece.
    var place: AssistantDraftPlace?
    /// What does in the piece what a question asks of the app; nil where nothing does (a draft's place).
    var acts: AssistantActing?

    /// What `question` is asked about, as `assistant.context` and `assistant.call` take it: its places and its words, which may
    /// name others.
    func fields(_ question: String) -> [String: JSONValue] {
        let asked = places.map { JSONValue.object(["onset": .int(Int($0.lowerBound.rounded())), "end": .int(Int($0.upperBound.rounded()))]) }
        return ["places": .array(asked), "question": .string(question)]
    }
}
