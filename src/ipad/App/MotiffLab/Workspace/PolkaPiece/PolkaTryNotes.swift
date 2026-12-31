import Combine
import Foundation
import QuartzCore

/// «Править ноты руками» (canvas B-31; brief 4.10.6): the notes of the row chosen on the sheet, changed one at a time on the falling lanes. The one owner of
/// the note chosen, the step and what was changed; it has the lanes' page (RollController) while the notes are changed, tells it where the sound
/// is, and sends each change to music-core through the draft's tries (`drafts.tryNote`), one after another. Nothing is applied: a change is in the try at once.
@MainActor
final class PolkaTryNotes: ObservableObject {
    /// The lines the notes go by.
    @Published var step = RollStep.sixteenths {
        didSet { if step != oldValue { tell() } }
    }
    /// The note chosen, where the last touch left it.
    @Published private(set) var chosen: RollAnswer.Placed?
    /// What was changed by hand; nil before it is read.
    @Published private(set) var answer: DraftTryNotesAnswer?
    let roll = RollController()

    private let draft: PolkaDraft
    private let tries: PolkaDraftTries
    private let text: UIText
    private var player: Player { draft.sound.player }
    /// How many changes music-core has not answered yet, and what the last answered one left: the note to choose as its notes come, and whether it is to be heard then.
    private var coming = (changes: 0, note: String?.none, rings: false)
    private var dark = false
    private var following: Set<AnyCancellable> = []

    init(draft: PolkaDraft, tries: PolkaDraftTries, text: UIText) {
        self.draft = draft
        self.tries = tries
        self.text = text
        let player = draft.sound.player
        draft.sound.$open.sink { [weak self] open in self?.show(open) }.store(in: &following)
        roll.$loaded.filter { $0 }.sink { [weak self] _ in self?.notesCame() }.store(in: &following)
        player.$tick.combineLatest(player.$state).sink { [roll] tick, state in
            roll.position(RollPosition(tick: tick, playing: state == .playing, at: CACurrentMediaTime()))
        }.store(in: &following)
        draft.sound.$repeating.sink { [weak self] on in self?.tellPassage(repeats: on) }.store(in: &following)
        // Told before the tempo changes.
        player.tempo.objectWillChange.receive(on: DispatchQueue.main).sink { [weak self] _ in self?.tellTempo() }.store(in: &following)
        DeviceSettings.shared.$values.sink { [roll] values in roll.showNames(values[PolkaLanesModel.namesSetting] != "off") }.store(in: &following)
        roll.playheadMoved = { [weak self] tick in self?.player.apply(.seekInLoop(tick)) }
        roll.playheadGestured = { [weak self] gesture in self?.player.handle(gesture) }
        roll.keyPressed = { [weak self] pitch, down in self?.player.press(pitch, down: down) }
        roll.spacePressed = { [weak self] in self?.draft.sound.press() }
        roll.blankTapped = { [weak self] in self?.draft.panels.paperTouched() }
        draft.edits(self)
    }

    /// Back to the sheet.
    func end() {
        following = []
        draft.edits(nil)
    }

    /// The dark theme, as the screen tells it: the lanes are drawn in it.
    func looks(dark: Bool) {
        self.dark = dark
        show(draft.sound.open)
    }

    // MARK: - What was changed

    /// Reads what was changed in the row chosen, before its notes show on the sheet and the lanes.
    func read(_ read: PolkaDraftNotes.Read) async {
        guard let variant = read.chosen else { return }
        let answer = await PieceCore(piece: draft.piece).draftTryNotes(draft.id, place: read.lanes.place, variant: variant).value
        let first = self.answer == nil
        self.answer = answer
        // Later the lanes are told with the notes changed, so that none jumps back meanwhile.
        if first { tell() }
    }

    /// The notes still there whose heads the sheet marks.
    var marked: [String] { answer?.changed.filter { !$0.removed }.map(\.id) ?? [] }

    /// What the note chosen was before it was changed; nil for one not changed or put in.
    var was: DraftTryNotesAnswer.Changed.Was? { change?.was }

    /// Whether the note chosen was changed or put in by hand.
    var changed: Bool { change != nil }

    private var change: DraftTryNotesAnswer.Changed? { answer?.changed.first { $0.id == chosen?.id } }

    var name: String { chosen.flatMap { roll.notes?.name(of: $0) } ?? "" }

    /// Where a note begins, «3.2».
    func place(of note: RollAnswer.Placed) -> String { player.barBeats.at(Double(note.onset))?.text ?? "" }

    /// The note chosen in words: «D диез второй октавы, 3.2, 1/16, было написано E».
    var spoken: String {
        guard let chosen else { return text["polkaDraft.notes.none"] }
        let name = text.format("polkaPiece.lanes.octave.\(chosen.pitch / RollAnswer.octave)", NoteNaming.said(name, text))
        let before = was.map { "\(text["polkaDraft.notes.legend.before"]) \(NoteNaming.said($0.name, text))" }
        return [name, place(of: chosen), chosen.value, before ?? (changed ? text["polkaDraft.notes.legend.changed"] : nil)].compactMap { $0 }.joined(separator: ", ")
    }

    // MARK: - The note chosen

    private func heard(_ asked: RollEdit.Asked) {
        switch asked {
        case .pick(let id): choose(roll.notes?.placed.first { $0.id == id })
        case .change(let note):
            PolkaSpeed.untilDrawn(PolkaSpeed.tap)
            // Led to another key it was heard under the finger.
            put(note, rings: note.pitch == chosen?.pitch)
        }
    }

    private func choose(_ note: RollAnswer.Placed?) {
        PolkaSpeed.untilDrawn(PolkaSpeed.tap)
        chosen = note
        tell()
    }

    /// The note after the one chosen or before it, or the first from the cursor on; the sound stands at it, so that one put in comes there.
    func chooseNext(_ forward: Bool) {
        let notes = roll.notes?.placed ?? []
        let at = notes.firstIndex { $0.id == chosen?.id }.map { $0 + (forward ? 1 : -1) } ?? notes.firstIndex { Double($0.onset) >= player.tick } ?? 0
        guard notes.indices.contains(at) else { return }
        choose(notes[at])
        player.apply(.seekInLoop(Double(notes[at].onset)))
    }

    /// The note chosen put a semitone, a step in time or a step of length further; nil where there is no room.
    func moved(pitch: Int = 0, onset: Int = 0, length: Int = 0) -> RollAnswer.Placed? {
        guard answer?.reason == nil, let row = draft.row else { return nil }
        return chosen?.moved(pitch: pitch, onset: onset * step.rawValue, length: length * step.rawValue, in: row.end)
    }

    func put(_ note: RollAnswer.Placed, rings: Bool = true) {
        chosen = note
        send("change", ["note": note.id, "pitch": note.pitch, "onset": note.onset, "length": note.length], rings: rings)
    }

    /// The note chosen as it was before; one put in goes.
    func putBack() {
        guard let chosen else { return }
        guard let was else { return remove() }
        put(RollAnswer.Placed(id: chosen.id, pitch: was.pitch, onset: was.onset, length: was.length))
    }

    // MARK: - The bar's buttons

    func remove() {
        guard let gone = chosen else { return }
        chosen = nil
        send("remove", ["note": gone.id])
    }

    /// A note a step long at the cursor, on a free key by what sounds there; it is chosen, to be led where it is wanted.
    func add() { send("add", ["onset": Int(player.tick), "step": step.rawValue]) }

    func undo() { send("undo") }
    func redo() { send("redo") }

    /// Why nothing can be changed, in words; nil when it can.
    var waits: String? { answer == nil || !roll.loaded ? text["polkaPiece.soundLoading.short"] : answer?.reason }

    // MARK: - One change after another

    private func send(_ edit: String, _ fields: [String: Any] = [:], rings: Bool = true) {
        coming.changes += 1
        tries.note(fields.merging(["edit": edit]) { $1 }) { [weak self] done in
            guard let self else { return }
            coming.changes -= 1
            if let done {
                (coming.note, coming.rings) = (done["note"] as? String, rings)
            } else {
                // The lanes let go of what was asked and is not done.
                (coming.note, coming.rings) = (chosen?.id, false)
                notesCame()
                tell()
            }
        }
    }

    // MARK: - The lanes

    /// The row's notes on the lanes, with what was changed in them.
    private func show(_ open: (piece: Int32, row: PolkaDraftRow)?) {
        guard let open else { return }
        roll.edit(edit(coming.note ?? chosen?.id), with: roll.shown.piece != open.piece)
        roll.show(open.piece, semitones: 0, hand: .both, dark: dark)
        tellPassage(repeats: draft.sound.repeating, end: open.row.end)
        tellTempo()
    }

    /// The notes on the lanes are others: the note chosen is as they have it, unless more changes are on their way, and what was done to it is heard.
    private func notesCame() {
        guard coming.changes == 0 else { return }
        let id = coming.note ?? chosen?.id, found = roll.notes?.placed.first { $0.id == id }
        // The notes before the last change came late: those with the note put in are still on their way.
        if coming.note != nil, found == nil { return }
        chosen = found
        if coming.rings, coming.note != nil, let chosen, !draft.sound.playing { ring(chosen) }
        (coming.note, coming.rings) = (nil, false)
    }

    /// The note heard alone, as long as it is, but no longer than a second.
    private func ring(_ note: RollAnswer.Placed) {
        let seconds = min(Double(note.length) / max(player.pace(at: Double(note.onset)) ?? 1, 1), 1)
        player.press(note.pitch, down: true)
        Task { [player] in
            try? await Task.sleep(for: .seconds(seconds))
            player.press(note.pitch, down: false)
        }
    }

    private func edit(_ selected: String?) -> RollEdit {
        RollEdit(step: step, selected: selected, changed: answer?.changed ?? [], written: text["polkaDraft.notes.was"]) { [weak self] in self?.heard($0) }
    }

    private func tell() { roll.edit(edit(chosen?.id)) }

    private func tellPassage(repeats: Bool, end: Int? = nil) {
        guard let end = end ?? draft.sound.open?.row.end else { return }
        roll.bind(0..<Double(end), once: !repeats)
    }

    private func tellTempo() {
        if let pace = player.pace(at: 0) { roll.tempo(pace) }
    }
}
