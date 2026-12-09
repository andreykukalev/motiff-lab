import Foundation

/// Closed notes (v1.18 «Сначала сам», plan items 2, 4 and 5): the one owner of which notes of the selection are closed on
/// the iPad, which hand, and what a hint has put back. The door «Сам» and its lens (lane `self`) only call it and read it;
/// what it holds is drawn by the score's page (`closed`, ipad-page/page-closed.ts: the notes vanish, the staves stay) and
/// the roll (`RollController.hidden`), each told by `changed`. It belongs to the selection: `end()` when the selection
/// changes or clears, in concert mode, on a view switch and with the screen. Never saved, never in undo (lead decision 11).
/// Not here: the lens, its hints' words and which door is passed (`DoorPath`).
@MainActor
final class ClosedNotes: ObservableObject {
    /// What a hint puts back: given notes by id (lane `self`'s «Первая нота»), one hand's notes, or the roll's notes of the
    /// stretch. The rhythm is not put back on the notes: it is a line of its own in the lens (lead decision 14, lane `self`).
    enum Part: Hashable, Sendable {
        case notes(Set<String>)
        case hand(right: Bool)
        case roll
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
    /// The hints drawn on the notes and the roll; they stay until `open`, `close` again or `end`.
    @Published private(set) var shown: Set<Part> = []
    /// Closed, then «Открыть ноты»: the notes show for the check, the stretch kept for «Закрыть снова».
    @Published private(set) var opened = false
    /// The selection's notes with their hands, read from music-core as they close; until then the selection's notes, no hand.
    @Published private(set) var notes: [Note] = []

    /// Reads the notes of the piece shown with their hands (`ScoreController`: music-core's `roll`); none when it cannot.
    var read: (@MainActor () async -> [Note])?
    /// Told whenever what the page and the roll draw changes.
    var changed: (@MainActor () -> Void)?
    /// The read under way: one that comes back after another close or `end` is for a stretch no longer closed.
    private var reading = 0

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
        let ids = Set(selection.noteIds)
        if !again { notes = selection.noteIds.map { Note(id: $0, onset: span.lowerBound, right: nil) } }
        reading += 1
        let asked = reading
        changed?()
        Task { [weak self] in
            guard let read = self?.read else { return }
            let all = await read()
            guard let self, asked == self.reading else { return }
            // Read: the selection's notes as music-core gives them, starting in the stretch (E-closed-4).
            if !all.isEmpty { notes = all.filter { ids.contains($0.id) && span.contains($0.onset) } }
            changed?()
        }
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

    /// The selection changed or cleared, concert mode, a view switch, the piece closed: everything open and forgotten.
    func end() {
        reading += 1
        guard span != nil else { return }
        span = nil
        hands = .both
        shown = []
        opened = false
        notes = []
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
            case .roll: break
            }
        }
        return Set(notes.filter { closes($0) }.map(\.id)).subtracting(back)
    }

    /// The notes hidden on the roll: the page's, unless the hint «В ролле» shows them there.
    var hiddenOnRoll: Set<String> {
        shown.contains(.roll) ? [] : hidden
    }

    /// Whether a note is in the hands closed: both take every note, one hand only its own (as «▶ Правая» plays it).
    private func closes(_ note: Note) -> Bool {
        switch hands {
        case .both: true
        case .right: note.right == true
        case .left: note.right == false
        }
    }

    /// What the page's `closed` is sent: the notes hidden (sorted, so the same state sends the same call), the stretch and the
    /// bars' label; no notes while nothing is hidden.
    func pageArgument(label: String) -> [String: Any] {
        let hidden = self.hidden
        guard let span, !hidden.isEmpty else { return ["notes": [String]()] }
        return ["notes": hidden.sorted(), "start": span.lowerBound, "end": span.upperBound, "label": label]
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

    /// Tells the page what is closed (ipad-page/page-closed.ts); after a render the page keeps it already, unless the web
    /// view's process was lost.
    func sendClosedNow() async {
        await scorePage.send(.closed, closedNotes.pageArgument(label: text["closed.label"]))
    }
}

extension ScoreWorkspace {
    /// The one owner of closed notes on this screen, the score's (lane `self` calls it from the door «Сам» and its lens).
    var closedNotes: ClosedNotes { score.closedNotes }

    /// What is closed changed: the page and the roll draw it.
    func closedChanged() {
        roll.hidden = closedNotes.hiddenOnRoll
        Task { await score.sendClosedNow() }
    }

    /// A view shown over the piece (a draft, other Notes; `ScoreScreenContent.switchShown`), or nil for the piece again:
    /// another view of the notes opens the piece's closed notes (E-closed-12).
    func viewShownOver(_ view: ScoreScreenContent.ShownView?) {
        if view != nil { closedNotes.end() }
    }
}
