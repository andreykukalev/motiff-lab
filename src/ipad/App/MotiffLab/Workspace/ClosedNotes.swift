import Foundation

/// Closed notes (v1.18 «Сначала сам», plan items 2, 4 and 5): the one owner of which notes of the selection are closed on
/// the iPad, which hand, and what a hint has put back. The door «Сам» and its lens (lane `self`) only call it and read it;
/// what it holds is drawn by the score's page (`closed`, ipad-page/page-closed.ts: the notes vanish, the staves stay), told by
/// `changed`. It belongs to the selection: `end()` when the selection
/// changes or clears, in concert mode, on a view switch and with the screen; only the shelf's arrow to a neighbouring own
/// phrase takes it along (`move`, 2.0 stage 3, brief 4.9.5). While the notes are open after a try it also holds the bars
/// the musician marked «сыграл иначе» (`differs`, brief 4.9.4), drawn by the page (`differs`, page-differs.ts). Never
/// saved, never in undo (lead decision 11).
/// Not here: what offers it (PolkaHiddenNotes), the hints' words and which door is passed.
@MainActor
final class ClosedNotes: ObservableObject {
    /// What a hint puts back: given notes by id (lane `self`'s «Первая нота») or one hand's notes. The rhythm is not put back on the notes: it is a line of its own in the lens (lead decision 14, lane `self`).
    enum Part: Hashable, Sendable {
        case notes(Set<String>)
        case hand(right: Bool)
    }

    /// A note of the selection as music-core gives it in the roll's answer: its onset and its hand, true for the right,
    /// false for the left, nil for none (MIDI, a part without a grand staff): the hand «▶ Правая» plays it with.
    struct Note: Equatable, Sendable {
        var id: String
        var onset: Double
        var right: Bool?
    }

    /// The closed stretch, the selection's span in ticks; nil while nothing is closed.
    @Published private(set) var span: Range<Double>?
    /// Which hand's notes are closed, as playback names the hands (one hand closed is what «▶ Правая» plays).
    @Published private(set) var hands = PlayerHands.both
    /// The hints drawn on the notes; they stay until `open`, `close` again or `end`.
    @Published private(set) var shown: Set<Part> = []
    /// Closed, then «Открыть ноты»: the notes show for the check, the stretch kept for «Закрыть снова».
    @Published private(set) var opened = false
    /// The selection's notes with their hands, read from music-core as they close; until then the selection's notes, no hand.
    @Published private(set) var notes: [Note] = []

    /// The bars the musician marked «сыграл иначе» while the notes are open after a try (brief 4.9.4, 6.8.8): by their
    /// printed numbers; they go with the next try (`close`, `move`) and with `end`.
    @Published private(set) var differs: Set<Int> = []

    /// Reads the notes of the piece shown with their hands (`ScoreController`: music-core's `roll`); none when it cannot.
    var read: (@MainActor () async -> [Note])?
    /// Told whenever what the page and the roll draw changes.
    var changed: (@MainActor () -> Void)?
    /// The read under way: one that comes back after another close or `end` is for a stretch no longer closed.
    private var reading = 0
    /// Every note of the piece shown as last read, kept while something is closed: another stretch closed meanwhile
    /// («фраза вперёд», `move`) has its notes' hands at once, with no frame of the other hand's notes.
    private var piece: [Note]?

    /// Whether the stretch's notes carry both hands, so a hand can be closed alone; false where they cannot be told apart:
    /// no choice of hands is shown.
    var handsOffered: Bool {
        span != nil && notes.contains { $0.right == true } && notes.contains { $0.right == false }
    }

    /// The door «Сам», «Закрыть снова»: the selection's notes vanish (only those starting in it: a note held into it from
    /// before stays, E-closed-4), `hands` closed, every hint taken back. Reads the notes' hands; tells `changed`.
    func close(_ selection: ScoreSelection, hands: PlayerHands) {
        let span = selection.onset..<selection.end
        // «Закрыть снова» on the same stretch keeps the hands already read, so one hand closes at once, never all shown first.
        let again = span == self.span
        self.span = span
        self.hands = hands
        shown = []
        opened = false
        differs = []
        let ids = Set(selection.noteIds)
        // Read: the selection's notes as music-core gives them, starting in the stretch (E-closed-4).
        let within: ([Note]) -> [Note] = { all in all.filter { ids.contains($0.id) && span.contains($0.onset) } }
        reading += 1
        if let piece {
            if !again { notes = within(piece) }
            changed?()
            return
        }
        if !again { notes = selection.noteIds.map { Note(id: $0, onset: span.lowerBound, right: nil) } }
        let asked = reading
        changed?()
        Task { [weak self] in
            guard let read = self?.read else { return }
            let all = await read()
            guard let self, asked == self.reading else { return }
            if !all.isEmpty {
                piece = all
                notes = within(all)
            }
            changed?()
        }
    }

    /// «Фраза вперёд» or «назад» while notes are closed or open after a try (2.0 stage 3, brief 4.9.5, O-04): the
    /// closing goes to `selection`, the neighbouring own phrase, with the same hands, its notes hidden at once; the
    /// hints drawn and the bars marked stay behind. Nothing while nothing is closed. Tells `changed`.
    func move(to selection: ScoreSelection) {
        guard span != nil else { return }
        close(selection, hands: hands)
    }

    /// «Сыграл иначе» set or taken off bar `bar` (its printed number), only while the notes are open after a try and
    /// the bar is one of the stretch's (`bars`, the place's). Tells `changed`.
    func toggleDiffers(_ bar: Int, in bars: ClosedRange<Int>) {
        guard span != nil, opened, bars.contains(bar) else { return }
        differs.formSymmetricDifference([bar])
        changed?()
    }

    /// Another hand closed (the lens's choice), the hints staying.
    func setHands(_ hands: PlayerHands) {
        guard span != nil, hands != self.hands else { return }
        self.hands = hands
        changed?()
    }

    /// A hint drawn: it stays until `open`, `close` again or `end`. Nothing while nothing is closed.
    func show(_ part: Part) {
        guard span != nil, !shown.contains(part) else { return }
        shown.insert(part)
        changed?()
    }

    /// «Открыть ноты»: every note shows again, the stretch kept (`opened`) for the check and «Закрыть снова».
    func open() {
        guard span != nil, !opened else { return }
        opened = true
        changed?()
    }

    /// Other notes stand in the closed stretch: theirs are read, and what is closed or opened for the check stays so. Tells `changed`.
    func readAgain(_ selection: ScoreSelection) {
        let wasOpened = opened
        piece = nil
        notes = selection.noteIds.map { Note(id: $0, onset: selection.onset, right: nil) }
        close(selection, hands: hands)
        if wasOpened { open() }
    }

    /// The selection changed or cleared, concert mode, a view switch, the piece closed: everything open and forgotten.
    func end() {
        reading += 1
        guard span != nil else { return }
        span = nil
        hands = .both
        shown = []
        opened = false
        differs = []
        notes = []
        piece = nil
        changed?()
    }

    /// The notes hidden now: the hands closed, less what the hints put back; none once opened.
    var hidden: Set<String> {
        guard span != nil, !opened else { return [] }
        var back = Set<String>()
        for part in shown {
            switch part {
            case .notes(let ids): back.formUnion(ids)
            case .hand(let right): back.formUnion(notes.filter { $0.right == right }.map(\.id))
            }
        }
        return Set(notes.filter { closes($0) }.map(\.id)).subtracting(back)
    }

    /// Whether a note is in the hands closed: both take every note, one hand only its own (as «▶ Правая» plays it).
    private func closes(_ note: Note) -> Bool {
        switch hands {
        case .both: true
        case .right: note.right == true
        case .left: note.right == false
        }
    }

    /// Whether a note that starts in `ticks`, a bar's, is hidden now.
    func hides(_ ticks: Range<Double>) -> Bool {
        let hidden = self.hidden
        return notes.contains { ticks.contains($0.onset) && hidden.contains($0.id) }
    }

    /// What the page's `closed` is sent: the notes hidden (sorted, so the same state sends the same call) and the stretch;
    /// no notes while nothing is hidden.
    var pageArgument: [String: Any] {
        let hidden = self.hidden
        guard let span, !hidden.isEmpty else { return ["notes": [String]()] }
        return ["notes": hidden.sorted(), "start": span.lowerBound, "end": span.upperBound]
    }

    /// What the page's `differs` is sent: while the notes are open after a try, each of `bars` (the place's, with its
    /// start) with whether it is marked and its words for a screen reader (`spoken`), and the word a marked one shows;
    /// no bars otherwise, so the marks go.
    func differsArgument(bars: [(bar: Int, tick: Double)], word: String, spoken: (Int, Bool) -> String) -> [String: Any] {
        guard span != nil, opened else { return ["bars": [[String: Any]]()] }
        let sent: [[String: Any]] = bars.map { bar in
            let on = differs.contains(bar.bar)
            return ["tick": bar.tick, "bar": bar.bar, "on": on, "label": spoken(bar.bar, on)]
        }
        return ["bars": sent, "word": word]
    }
}

extension ClosedNotes.Note {
    /// Each note of music-core's roll answer with its onset and hand (`RollAnswer.notes`: seven numbers a note, its onset
    /// first and its hand sixth, `PianoRollData.HandLeft` 1 and `HandRight` 2).
    static func all(in roll: RollAnswer) -> [Self] {
        roll.ids.enumerated().compactMap { index, id in
            let at = index * RollAnswer.noteFields
            guard at + RollAnswer.noteFields <= roll.notes.count else { return nil }
            let hand = roll.notes[at + 5]
            return Self(id: id, onset: Double(roll.notes[at]), right: hand == 2 ? true : hand == 1 ? false : nil)
        }
    }
}

/// The score's part: the notes read for their hands, and the page told what is closed, now and after every render.
extension ScoreController {
    /// Reads the notes' hands from music-core's roll answer of the piece shown (`ClosedNotes.read`).
    func readClosedNotes() async -> [ClosedNotes.Note] {
        guard let piece else { return [] }
        return await PieceCore(piece: piece.id).roll(nil).value.map(ClosedNotes.Note.all(in:)) ?? []
    }

    /// Tells the page what is closed (ipad-page/page-closed.ts) and, while the notes are open after a try, the place's
    /// bars with those marked «сыграл иначе» (page-differs.ts); after a render the page keeps both already, unless the
    /// web view's process was lost.
    func sendClosedNow() async {
        await scorePage.send(.closed, closedNotes.pageArgument)
        await scorePage.send(.differs, differsArgument)
    }

    /// The same, posted without waiting for the page (`ClosedNotes.changed`): a change of what is closed made with a
    /// change of the place reaches the page before the place's band does, so no frame shows the notes between them.
    func postClosed() {
        guard shown else { return }
        scorePage.post(.closed, closedNotes.pageArgument)
        scorePage.post(.differs, differsArgument)
    }

    private var differsArgument: [String: Any] {
        closedNotes.differsArgument(bars: differBars(), word: text["closed.differs.word"]) { bar, on in
            text.format(on ? "closed.differs.on" : "closed.differs.off", String(bar))
        }
    }

    /// The bars of the stretch open after a try, each with its start: the place's bars as the selection names them and
    /// the beats hold them; none while nothing is open or the beats are not set.
    private func differBars() -> [(bar: Int, tick: Double)] {
        guard closedNotes.opened, let place = selectionModel.selection, place.firstBar <= place.lastBar else { return [] }
        return (place.firstBar...place.lastBar).compactMap { bar in
            phraseSigns.barBeats.span(bars: bar...bar).map { (bar, $0.lowerBound) }
        }
    }

    /// The page's mark «сыграл иначе» touched on bar `bar`: set or taken off, where that bar is the place's.
    func toggleDiffers(_ bar: Int) {
        guard let place = selectionModel.selection, place.firstBar <= place.lastBar else { return }
        closedNotes.toggleDiffers(bar, in: place.firstBar...place.lastBar)
    }
}
