import Foundation

/// What the piece's screen gives its assistant's panel from outside the piece: the app's one consent, and what opens over
/// the piece.
struct PolkaAssistantLinks {
    /// The window to sign in, or a part of «Настройки»: «Учётная запись и тариф» with what Pro has, «ИИ» with the model and its key.
    enum Way: Equatable {
        case signIn
        case settings(PolkaSettingsSection)
    }

    let consent: AssistantConsent
    let open: (Way) -> Void
}

/// The open piece's assistant with the piece's own words and notes (brief 4.14; canvas B-24): what a question is asked
/// about, as the panel says it and as music-core takes it, the way it is sent, the places an answer names shown in the
/// notes, and a conversation deleted with its way back. While a draft is open on its sheet, the assistant is about the draft's place, and what
/// it names shows there. It holds no state: the question and what stands in its way are
/// `AssistantDesk`'s, the conversations `AssistantConversations`', both the piece's tools' (PolkaPieceTools).
@MainActor
struct PolkaPieceAssistant {
    let session: PolkaPieceSession

    init(_ session: PolkaPieceSession) {
        self.session = session
    }

    private var assistant: AssistantController { session.tools.assistant }
    private var selection: ScoreSelection? { session.score.selectionModel.selection }

    /// The draft on its sheet, which the assistant is about then.
    private var draft: PolkaDraft? { session.tools.drafts.open }

    /// The place of the open draft as a question's chip names it: «Тема 1–8 · черновик»; nil while none is open.
    var draftPlace: PolkaPanelPlace? {
        guard let draft, let bars = draft.bars else { return nil }
        let words = session.text["polkaDraft.asked.draft"]
        return PolkaPanelPlace(name: draft.name == bars.text ? "" : draft.name, handwritten: false, bars: "\(bars.text) · \(words)", barsSpoken: "\(bars.words(session.text)), \(words)")
    }

    /// The places the next question is about, a draft's place where it stands in the piece; none when it is about the whole piece.
    var places: [PolkaAttachedPlace] {
        guard let draft else { return PolkaAskedPlaces(session).places }
        return draft.from?.inPiece.map { [PolkaAskedPlaces(session).place(Double($0.onset)..<Double($0.end))] } ?? []
    }

    /// What the next question is about, in the words an exchange keeps: «тема, такты 1–8; такты 13–16», «Вся пьеса».
    var about: String {
        // It goes with the question: a draft's own name is not in the consent (0045), so it stays on the chip.
        if let draftPlace { return draftPlace.barsSpoken ?? draftPlace.bars }
        let places = places
        return places.isEmpty ? session.text["polkaPiece.assistant.aboutPiece"] : places.map(\.shown.said).joined(separator: Self.between)
    }

    private static let between = "; "

    /// What a question kept was about: the places attached to it, and the bars it named in its words.
    static func about(_ exchange: AssistantExchange, _ text: UIText) -> String {
        ([exchange.scope] + (exchange.named ?? []).map { BarSpan(bars: $0).words(text) }).filter { !$0.isEmpty }.joined(separator: between)
    }

    /// The field's words while nothing is written in it: the name the musician gave the one place, or that it is this place, these
    /// places or the piece; `more` in a conversation begun.
    func prompt(more: Bool) -> String {
        if draft != nil { return session.text[more ? "polkaPiece.assistant.field.more" : "polkaPiece.assistant.field.place"] }
        if more { return session.text["polkaPiece.assistant.field.more"] }
        let places = places
        guard let first = places.first else { return session.text["polkaPiece.assistant.field.piece"] }
        if places.count > 1 { return session.text["polkaPiece.assistant.field.places"] }
        return first.given.map { session.text.format("polkaPiece.assistant.field.named", $0) } ?? session.text["polkaPiece.assistant.field.place"]
    }

    /// A conversation begun or another opened: its questions are about the place chosen in the notes, or the whole piece.
    func begin() {
        let chosen = selection.map { $0.onset..<$0.end }
        assistant.desk.place { $0 = .beginning(with: chosen) }
    }

    /// «Отметить в нотах»: the notes are shown, and the next place chosen there is attached to the question (PolkaAssistantMarking).
    func mark() {
        assistant.desk.place { $0.mark(true) }
        uncoverNotes()
        session.show(PolkaSessionNotice(text: session.text["polkaPiece.assistant.add.waits"]))
    }

    /// The ready questions of what the next question is about. An answer that closes takes its rings from the notes.
    func readReady() async {
        let open = assistant.ready.answered?.exchange.reply
        await assistant.ready.read(session.piece.id, about: places.map(\.ticks), scope: about)
        guard let open, assistant.ready.answered == nil else { return }
        // Under «Разговор» the rings may be those of an answer there.
        if assistant.tabs.open == .ready || marks(open.listed, in: session.score.ringed) { clearShown() }
    }

    /// The ready question `id` answered in «Готовые ответы», read anew first, for the notes may have changed under the panel; the places
    /// it lists are ringed in the notes.
    func answer(ready id: String) async {
        await readReady()
        guard let answer = assistant.ready.answer(id) else { return }
        if answer.listed.isEmpty { clearShown() } else { mark(answer.listed) }
    }

    /// «Все вопросы»: the open answer and its rings in the notes go.
    func closeReady() {
        assistant.ready.close()
        clearShown()
    }

    /// «Обсудить»: a new conversation that begins with the open answer, about the same places; nothing is sent.
    /// Read anew first, as for an answer: one the notes have left behind closes instead.
    func discuss() async {
        await readReady()
        guard let answered = assistant.ready.answered else { return }
        assistant.conversations.discuss(answered.exchange, answer: answered.text)
        assistant.tabs.show(.talk)
    }

    /// The piece's conversations read, those kept before 1.28 with their bars as the paper numbers them.
    func loadConversations() async {
        let core = PieceCore(piece: session.piece.id)
        await assistant.conversations.load(piece: session.piece.own?.id) { await core.earlierBars().value }
    }

    /// Sends the question in the field, with time asked for its answer should the app leave the screen meanwhile.
    func send(through relay: AssistantRelay) {
        let within = draft.flatMap { draft in draft.place.map { AssistantDraftPlace(draft: draft.id, place: $0, variant: session.tools.drafts.offers.asked, label: about) } }
        // In a draft the app does nothing of the piece at the assistant's word.
        let ask = AssistantAsk(piece: session.piece.id, places: places.map(\.ticks), scope: about,
                               language: session.text.language, relay: relay, place: within, acts: within == nil ? session.tools.acts : nil)
        session.tools.acts.session = session
        let desk = assistant.desk
        BackgroundTime.run { await desk.send(about: ask) }
    }

    /// A place an answer names, ringed in the notes and brought into view, over the piece's PDF and in
    /// place of what stands over the notes (PolkaPlacesBeside, the panel «Падающие ноты») the notes with it; the musician's own place
    /// stays. The whole piece's sound stops.
    func show(_ place: BarSpan) {
        show(place, among: [])
    }

    /// A place of those an answer lists, brought into view, all of them ringed.
    /// While a draft is open its sheet goes there; to a place it does not have the draft gives way.
    func show(_ place: BarSpan, among places: [BarSpan]) {
        if let draft {
            if draft.seek(bar: place.bars.lowerBound) { return }
            session.tools.drafts.close()
        }
        session.sheet.eye.open()
        mark([place] + places.filter { $0 != place }, scroll: true)
        uncoverNotes()
    }

    /// A place the question is about, brought into view.
    func show(_ place: PolkaAttachedPlace) {
        let score = session.score
        session.sheet.eye.open()
        Task { await score.reveal(place.ticks.lowerBound) }
        uncoverNotes()
    }

    /// Whether the notes show the rings of just these places.
    func marks(_ places: [BarSpan], in ringed: [Fact.Place]) -> Bool {
        let mine = session.score.rings(places, beats: session.player.barBeats)
        return !mine.isEmpty && Set(mine.map { $0.onset..<$0.end }) == Set(ringed.map { $0.onset..<$0.end })
    }

    /// With `scroll` the first comes into view. Changes `ScoreController.ringed`.
    private func mark(_ places: [BarSpan], scroll: Bool = false) {
        session.score.highlight(session.score.rings(places, beats: session.player.barBeats), scroll: scroll)
    }

    private func uncoverNotes() {
        // After the place: under the window the page goes to it at once, and keeps it in the room its closing gives (page-top.ts).
        session.tools.window.leave()
        session.tools.acts.beside?.leave(in: session)
        session.tools.acts.toNotes()
    }

    /// An answer's action `id`: the place it names heard once as written, and then with `draft` in their place where it
    /// compares the two; the chosen place stays. A draft that no longer fits the notes says so. Starts or stops the sound; over the
    /// piece's PDF, which is never played, the notes show again.
    func hear(_ id: String, _ place: AssistantAnswer.Place, against draft: AssistantComparedDraft?) {
        guard let span = place.address.flatMap(session.player.barBeats.ticks(of:)) else { return }
        self.draft?.pause()
        let semitones = session.player.sound.semitones
        let core = PieceCore(piece: session.piece.id)
        session.tools.acts.toNotes()
        session.tools.answersSound.press(id, over: span) { [weak session] in
            guard let written = await core.playback(PlayerSound(semitones: semitones, written: draft != nil).request).value else { return [] }
            guard let draft else { return [PlaybackScore(written).notes] }
            let drafted = await core.playback(draft.playback(semitones: semitones))
            guard let compared = drafted.value else {
                if let refusal = drafted.message { session?.show(PolkaSessionNotice(text: refusal)) }
                return []
            }
            return [PlaybackScore(written).notes, PlaybackScore(compared).notes]
        }
    }

    /// «Послушать все места подряд»: each of `places` once as written, one after another; a place with no notes is passed over. Starts or
    /// stops the sound.
    func hear(_ id: String, _ places: [AssistantAnswer.Place]) {
        let spans = places.compactMap(\.address).compactMap(session.player.barBeats.ticks(of:))
        let request = PlayerSound(semitones: session.player.sound.semitones).request
        let core = PieceCore(piece: session.piece.id)
        draft?.pause()
        session.tools.acts.toNotes()
        session.tools.answersSound.press(id) {
            guard let written = await core.playback(request).value else { return [] }
            let notes = PlaybackScore(written).notes
            return spans.map { PolkaHeardAlone<String>.Pass($0, of: notes) }.filter { !$0.notes.isEmpty }
        }
    }

    /// «Показать рядом»: two `places` of an answer one under the other over the notes (PolkaPieceCompare). Changes what stands over them.
    func showBeside(_ places: [AssistantAnswer.Place]) {
        let ticks = places.compactMap(\.address).compactMap(session.player.barBeats.ticks(of:))
        guard ticks.count == 2, let beside = session.tools.acts.beside else { return }
        draft?.pause()
        session.tools.acts.toNotes()
        beside.leave(for: .places(ticks.sorted { $0.lowerBound < $1.lowerBound }), in: session)
    }

    /// The panel closed, not gone from over the PDF to the notes: nothing it ringed stays in them.
    func clearShown() {
        session.score.highlight([], scroll: false)
    }

    /// The panel put away with the others: what it ringed goes with it, given back for its return (`bringBackShown`).
    func hideShown() -> [Fact.Place] {
        let shown = session.score.ringed
        clearShown()
        return shown
    }

    func bringBackShown(_ places: [Fact.Place]) {
        session.score.highlight(places, scroll: false)
    }

    /// «Удалить разговор», told on the piece's line with «Вернуть».
    func delete(_ chat: AssistantChat) {
        let open = chat.id == assistant.conversations.currentId
        assistant.conversations.delete(chat.id)
        if open { begin() }
        let told = PolkaSessionNotice(text: session.text["polkaPiece.assistant.chats.deleted"], offer: .putConversationBack)
        if draft == nil { session.show(told) } else { session.tools.drafts.told.show(told) }
    }

    /// «Вернуть» of a conversation deleted.
    func putConversationBack() {
        session.closeNotice()
        session.tools.drafts.told.close(offering: .putConversationBack)
        assistant.conversations.putBack()
    }
}
