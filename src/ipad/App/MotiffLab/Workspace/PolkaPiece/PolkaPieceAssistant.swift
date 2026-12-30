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
/// notes, and a conversation deleted with its way back. It holds no state: the question and what stands in its way are
/// `AssistantDesk`'s, the conversations `AssistantConversations`', both the piece's tools' (PolkaPieceTools).
@MainActor
struct PolkaPieceAssistant {
    let session: PolkaPieceSession

    init(_ session: PolkaPieceSession) {
        self.session = session
    }

    private var assistant: AssistantController { session.tools.assistant }
    private var selection: ScoreSelection? { session.score.selectionModel.selection }

    /// The chosen place the next question is about; nil when it is about the whole piece.
    var place: PolkaPanelPlace? {
        guard let selection, !assistant.desk.scope.isWholePiece(selection) else { return nil }
        return session.panelPlace(selection)
    }

    /// What the next question is about, as the panel's row says it.
    var about: PolkaPanelPlace { place ?? Self.wholePiece(session.text) }

    static func wholePiece(_ text: UIText) -> PolkaPanelPlace {
        PolkaPanelPlace(name: text["polkaPiece.assistant.aboutPiece"], handwritten: false, bars: "", swatch: false)
    }

    /// The field's words while nothing is written in it: the place's own name, or that it is this place, or the piece;
    /// `more` in a conversation begun.
    func prompt(more: Bool) -> String {
        let form = more ? ".more" : ""
        guard let place else { return session.text["polkaPiece.assistant.field.piece" + form] }
        return place.handwritten ? session.text.format("polkaPiece.assistant.field.named" + form, place.name)
            : session.text["polkaPiece.assistant.field.place" + form]
    }

    /// The piece's conversations read, those kept before 1.28 with their bars as the paper numbers them.
    func loadConversations() async {
        let core = PieceCore(piece: session.piece.id)
        await assistant.conversations.load(piece: session.piece.own?.id) { await core.earlierBars().value }
    }

    /// Sends the question in the field, with time asked for its answer should the app leave the screen meanwhile.
    func send(through relay: AssistantRelay) {
        let ask = AssistantAsk(piece: session.piece.id, selection: selection, wholePiece: place == nil, scope: about.said,
                               language: session.text.language, relay: relay, acts: session.tools.acts)
        session.tools.acts.session = session
        let desk = assistant.desk
        BackgroundTime.run { await desk.send(about: ask) }
    }

    /// A place an answer names, ringed in the notes and brought into view, over the piece's PDF and in
    /// place of what stands over the notes (PolkaPlacesBeside, the window «Падающие ноты») the notes with it; the musician's own place
    /// stays. The whole piece's sound stops.
    func show(_ place: BarSpan) {
        session.sheet.eye.open()
        session.score.ring(place, beats: session.player.barBeats)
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
        let semitones = session.player.sound.semitones
        let core = PieceCore(piece: session.piece.id)
        session.tools.acts.toNotes()
        session.tools.answersSound.press(id, over: span) { [weak session] in
            guard let written = await core.playback(PlayerSound(semitones: semitones).request).value else { return [] }
            guard let draft else { return [PlaybackScore(written).notes] }
            let drafted = await core.playback(draft.playback(semitones: semitones))
            guard let compared = drafted.value else {
                if let refusal = drafted.message { session?.show(PolkaSessionNotice(text: refusal)) }
                return []
            }
            return [PlaybackScore(written).notes, PlaybackScore(compared).notes]
        }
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
        assistant.conversations.delete(chat.id)
        session.show(PolkaSessionNotice(text: session.text["polkaPiece.assistant.chats.deleted"], offer: .putConversationBack))
    }

    /// «Вернуть» of a conversation deleted.
    func putConversationBack() {
        session.closeNotice()
        assistant.conversations.putBack()
    }
}
