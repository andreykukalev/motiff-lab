import SwiftUI

/// Piano fingering on the score (version 1.10, ADR 0039; the fingering spec, items 1–9): the suggestion asked for the
/// selection («Аппликатура» in its menu, `fingering.suggest`, both hands, the hand size this iPad keeps) and its card at the
/// selection, the way chosen, the fingers the player fixed while it shows (each a condition the rest is worked out again
/// around), and the 1–5 pad at a digit or a notehead tapped. The digits are the notation's: the player's own engraved
/// graphite with the notes, a suggestion shown plum (`notation`'s "suggestedFingers", `OpenPiece.fingers`). Nothing here
/// is saved: «Оставить» and the pad make the player's own fingering through the controller (`fingering.set`,
/// `fingering.remove`, one step of the Pen's history each). Free (on the device).
@MainActor
final class FingeringModel: ObservableObject {
    /// Whether «Оставить» keeps the suggestion here: on the piece's own notes as written; a draft (no marks without a
    /// format change, the 1.10 plan) and notes only shown over the piece show it alone; in another key the player's
    /// fingers belong to the written notes, so the draft in this key is saved first (the plan's decision 5).
    enum Keeping: Equatable, Sendable {
        case keeps, draft, shownOnly, otherKey

        /// The line said in place of «Оставить»; nil where it keeps.
        var why: String? {
            switch self {
            case .keeps: nil
            case .draft: "fingering.inDraft"
            case .shownOnly: "fingering.onlyShown"
            case .otherKey: "fingering.otherKey"
            }
        }
    }

    /// The passage a suggestion is asked for: its span, its notes, what «Оставить» does there and the semitones shown.
    struct Passage: Equatable, Sendable {
        let onset: Double
        let end: Double
        let notes: Set<String>
        let keeping: Keeping
        let semitones: Int
    }

    /// What music-core answered for the passage, the way shown and the fingers the player fixed while it shows.
    struct Suggestion: Equatable, Sendable {
        var answer: FingeringAnswer
        var strategy: String
        var fixed: [String: Int]

        /// The way shown: the one chosen, else the first answered.
        var way: FingeringAnswer.Way? { answer.strategies.first { $0.strategy == strategy } ?? answer.strategies.first }
    }

    /// The 1–5 pad open at a digit or a notehead tapped: the note, its finger now (nil for none), where it is, and whether
    /// «Убрать» takes something away (a finger the player fixed or their own).
    struct Pad: Equatable {
        let noteId: String
        let finger: Int?
        var at: CGPoint
        let removable: Bool
        /// The player's own finger on it, which «Убрать» takes away where no finger is fixed.
        let own: Int?
    }

    /// What a choice on the pad does: ask again with the fingers fixed, or change the player's own fingering.
    enum PadChoice: Equatable {
        case askAgain
        case own(FingerChange)
    }

    /// A call asked: its request and its number; an answer to an older one is left (`answered`).
    struct Ask: Sendable {
        let request: String
        let number: Int
    }

    /// The passage whose card is open; nil while none is.
    @Published private(set) var passage: Passage?
    /// The suggestion shown for it; nil until music-core answered.
    @Published private(set) var suggestion: Suggestion?
    /// Whether a call is under way.
    @Published private(set) var asking = false
    /// music-core's words when it refused the passage, until the next call.
    @Published private(set) var problem: String?
    @Published private(set) var pad: Pad?
    /// The toast after «Оставить», with «Отменить», for a while (`SelectionModel.toastSeconds`, as the selection's); nil
    /// while none shows.
    @Published private(set) var kept: Kept?

    /// A suggestion just kept: the change it made, which the toast's «Отменить» takes back.
    struct Kept: Equatable {
        let change: FingerChange
        var id = UUID()
    }
    /// The facts of the way shown, told as they change (none once the card closes): Insights' «Как подобрана аппликатура»
    /// (`InsightsController.showFingering`, wired by the workspace).
    var factsShown: (@MainActor ([PlacedFact]) -> Void)?
    private var asked = 0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// `fingering.suggest`'s fields for a passage: its span, the hand this iPad keeps, the fingers fixed and the semitones
    /// shown; both hands and every way, music-core's defaults.
    static func request(_ passage: Passage, hand: HandSize, fixed: [String: Int]) -> [String: Any] {
        var fields: [String: Any] = ["span": ["onset": Int(passage.onset), "end": Int(passage.end)], "handSize": hand.rawValue]
        if !fixed.isEmpty { fields["fixed"] = fixed.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value).fields } }
        return KeyChoice.fields(fields, moved: passage.semitones)
    }

    /// Another piece, or a view shown over it: nothing of the last one's.
    func open() {
        _ = close()
    }

    /// The card opens for `passage` (another passage drops the fingers fixed for the last one) and the call to ask:
    /// with the fingers fixed so far, for the hand kept on this iPad now.
    func ask(for passage: Passage) -> Ask {
        if self.passage != passage {
            suggestion = nil
            pad = nil
        }
        self.passage = passage
        asking = true
        problem = nil
        asked += 1
        let fields = Self.request(passage, hand: HandSize.saved(in: defaults), fixed: suggestion?.fixed ?? [:])
        return Ask(request: facadeRequest(fields), number: asked)
    }

    /// music-core's answer to `ask`: the suggestion shown, its way kept where it still came out, its facts told; true when
    /// what the page shows changed. A refusal is said and the suggestion before it stays; an answer to an older call, or
    /// one after the card closed, is left.
    func answered(_ answer: PieceCore.Answer<FingeringAnswer>, to ask: Ask, text: UIText) -> Bool {
        guard ask.number == asked, passage != nil else { return false }
        asking = false
        guard let value = answer.value else {
            problem = answer.message ?? text["fingering.notWorkedOut"]
            return false
        }
        let before = suggestion
        let strategy = before.map(\.strategy).flatMap { kept in value.strategies.contains(where: { $0.strategy == kept }) ? kept : nil }
        suggestion = Suggestion(answer: value, strategy: strategy ?? value.strategies.first?.strategy ?? "", fixed: before?.fixed ?? [:])
        tellFacts(before: before?.way?.facts)
        return suggestion != before
    }

    /// Another way shown; true when it is another.
    func choose(_ strategy: String) -> Bool {
        guard let before = suggestion, before.way?.strategy != strategy, before.answer.strategies.contains(where: { $0.strategy == strategy }) else { return false }
        suggestion?.strategy = strategy
        tellFacts(before: before.way?.facts)
        return true
    }

    /// The card closed («Убрать», another selection, the notes changed): true when a suggestion was on the page.
    func close() -> Bool {
        let shown = suggestion != nil
        let facts = suggestion?.way?.facts
        passage = nil
        suggestion = nil
        asking = false
        problem = nil
        pad = nil
        asked += 1
        tellFacts(before: facts)
        return shown
    }

    /// The suggestion's fingers to engrave plum: the way's, but where the player's own finger shows (`own`, none in another
    /// key, where they are not on the page).
    func shown(own: [String: Int]) -> [FingerPick] {
        (suggestion?.way?.fingers ?? []).filter { own[$0.noteId] == nil }.map { FingerPick(noteId: $0.noteId, finger: $0.finger) }
    }

    /// The notes of the digits shown whose finger the ways give differently.
    func differ(own: [String: Int]) -> [String] {
        let drawn = Set(shown(own: own).map(\.noteId))
        return (suggestion?.answer.differ ?? []).filter(drawn.contains)
    }

    /// «Оставить»: the fingers shown as the player's own (`own` before), one change; nil where it does not keep here or
    /// would change nothing (every digit shown the player's already), which turns «Оставить» off.
    func keep(own: [String: Int]) -> FingerChange? {
        guard passage?.keeping == .keeps, suggestion != nil else { return nil }
        let fingers = Dictionary(shown(own: own).map { ($0.noteId, Optional($0.finger)) }) { first, _ in first }
        let change = FingerChange(setting: fingers, from: own)
        return change.isEmpty ? nil : change
    }

    /// A digit or a notehead tapped (`id`, at `point`): the pad opens there, on a note of the suggestion's passage, or one
    /// whose own finger the player may set here (`ownEditable`); false otherwise. `own`: the player's fingers shown.
    @discardableResult
    func pick(_ id: String, at point: CGPoint, own: [String: Int], ownEditable: Bool) -> Bool {
        let inPassage = passage?.notes.contains(id) == true
        guard inPassage || ownEditable else { return false }
        let fixed = inPassage ? suggestion?.fixed[id] : nil
        let suggested = inPassage ? suggestion?.way?.fingers.first(where: { $0.noteId == id })?.finger : nil
        let mine = ownEditable ? own[id] : nil
        pad = Pad(noteId: id, finger: fixed ?? own[id] ?? suggested, at: point, removable: fixed != nil || mine != nil, own: mine)
        return true
    }

    /// A finger (1–5) or «Убрать» (nil) chosen on the pad, which closes: in the suggestion's passage a finger is fixed (or
    /// a fixed one let go) and the rest asked again; on a note with the player's own finger (which the suggestion leaves
    /// as it is, `shown`), and elsewhere, a change of their own fingering (`own`, theirs now). Nil when nothing changes.
    func choose(_ finger: Int?, own: [String: Int]) -> PadChoice? {
        guard let pad else { return nil }
        self.pad = nil
        if pad.own == nil, passage?.notes.contains(pad.noteId) == true, suggestion != nil, finger != nil || suggestion?.fixed[pad.noteId] != nil {
            suggestion?.fixed[pad.noteId] = finger
            return .askAgain
        }
        // The player's own, or outside it: another finger than the player's own, or their own taken away.
        guard finger.map({ $0 != pad.own }) ?? (pad.own != nil) else { return nil }
        return .own(FingerChange(setting: [pad.noteId: finger], from: own))
    }

    /// Shows the toast after «Оставить» for a while.
    func showKept(_ change: FingerChange) {
        let shown = Kept(change: change)
        kept = shown
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(SelectionModel.toastSeconds))
            if self?.kept == shown { self?.kept = nil }
        }
    }

    /// The toast put away (✕, or its «Отменить»): the change it showed, nil with none.
    func closeKept() -> FingerChange? {
        defer { kept = nil }
        return kept?.change
    }

    /// The mark the pad shows at moved on the page; false with no pad.
    func movePad(to point: CGPoint) -> Bool {
        guard pad != nil else { return false }
        pad?.at = point
        return true
    }

    func closePad() {
        pad = nil
    }

    private func tellFacts(before: [PlacedFact]?) {
        let facts = suggestion?.way?.facts ?? []
        if facts != (before ?? []) { factsShown?(facts) }
    }
}

/// ScoreController's part of the fingering: the suggestion asked and engraved, the pad's choices, the player's own
/// fingering changed through music-core and the page told.
extension ScoreController {
    /// What «Оставить» does on the notes shown (`FingeringModel.Keeping`).
    var fingeringKeeping: FingeringModel.Keeping {
        if piece?.draft != nil { return .draft }
        if piece?.shownOnly != false { return .shownOnly }
        return semitonesShown == 0 ? .keeps : .otherKey
    }

    /// The player's own fingers as the marks have them (`PenScore`: a change of them is made against these).
    var ownFingers: [String: Int] { marksModel.marks.fingers }

    /// The player's own fingers on the page: none in another key (music-core leaves them out, the plan's decision 5).
    var ownFingersShown: [String: Int] {
        semitonesShown == 0 ? ownFingers : [:]
    }

    /// «Аппликатура» in the selection's menu: the card opens at the selection and music-core works the fingers out for its
    /// notes. Not on a guitar version (its fingers are the guitar's).
    func suggestFingering() {
        guard let selection = selectionModel.selection, !selection.noteIds.isEmpty, guitar.shown == nil else { return }
        closeCardAtMark()
        let passage = FingeringModel.Passage(onset: selection.onset, end: selection.end, notes: Set(selection.noteIds), keeping: fingeringKeeping, semitones: semitonesShown)
        Task { await askFingering(passage) }
    }

    /// Asks music-core for the passage's fingers, with those fixed so far; the pages are engraved again with them when the
    /// suggestion shown changed.
    private func askFingering(_ passage: FingeringModel.Passage) async {
        guard let piece else { return }
        let ask = fingering.ask(for: passage)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(ask.request)
        guard self.piece?.id == piece.id, fingering.answered(answer, to: ask, text: text) else { return }
        await showFingers()
    }

    /// The suggestion shown changed, the notes did not: the pages the screen shows (A4, a layout for the screen, another
    /// key) engraved with its fingers, or taken from those kept (`LargerNotesModel`, by options, semitones and fingers),
    /// and drawn; only what is shown is engraved. Nothing is engraved when the pages shown carry the same fingers (another
    /// way that fingers the passage alike) or show a guitar version, but the page is told what it takes
    /// (`sendFingeringNow`); nothing is drawn when the notes began to be engraved again meanwhile (their render shows the
    /// suggestion as it is then) or another suggestion came.
    func showFingers() async {
        guard let piece else { return }
        let fingers = fingersEngraved
        guard fingers != largerNotes.shownFingers, guitar.shown == nil else { return await sendFingeringNow() }
        let engravings = notesEngravings
        let options = largerNotes.shown ?? Engraver.a4(evenBars: DeviceSettings.shared.isOn("score.evenBars"))
        let made = await largerNotes.engraving(options, of: piece, semitones: keyModel.shown, fingers: fingers)
        guard self.piece?.id == piece.id, notesEngravings == engravings, fingersEngraved == fingers else { return }
        if case .failure(let error) = made {
            showProblem(error.message)
            return await sendFingeringNow()
        }
        await render()
    }

    /// Another way chosen on the card: its fingers engraved.
    func chooseFingering(_ strategy: String) {
        guard fingering.choose(strategy) else { return }
        Task { await showFingers() }
    }

    /// «Убрать» on the card, another selection, or a view where it no longer belongs: the plum digits go, and the page no
    /// longer takes a notehead's tap for the pad, whether a suggestion showed or not (still asking, refused).
    func closeFingering() {
        let shown = fingering.close()
        Task { if shown { await showFingers() } else { await sendFingeringNow() } }
    }

    /// «Оставить» (off while it would change nothing): the fingers shown become the player's own, one change of the marks
    /// and one step of the Pen's history, made in the Pen's queue; they are engraved graphite (`changeFingers`, whose
    /// render tells the page), and the toast says so.
    func keepFingering() {
        guard let change = fingering.keep(own: ownFingersShown) else { return }
        _ = fingering.close()
        // Its toast carries «Отменить»: the Pen's Undo, which shows only with the Pen on (E-fingering-12).
        penModel.setFingers(change) { [weak self] made in
            guard let self else { return }
            // Nothing changed in the queue's turn (a change before it set the same): the plum digits still go.
            guard let made else {
                Task { await self.showFingers() }
                return
            }
            self.fingering.showKept(made)
        }
    }

    /// «Отменить» on the toast after «Оставить»: the Pen's Undo of that step, while it is still the Pen's last.
    func undoKeptFingering() {
        guard let kept = fingering.closeKept() else { return }
        penModel.undo(fingers: kept)
    }

    /// The selection moved off the passage the card is open for: the card closes (E-fingering-5).
    func fingeringFollows(_ selection: ScoreSelection?) {
        guard let passage = fingering.passage, selection?.onset != passage.onset || selection?.end != passage.end else { return }
        closeFingering()
    }

    /// A digit tapped, or a notehead while the page takes them (`PageEvent.finger`): any card at a mark closes and the pad
    /// opens at it, where the note is the suggestion's or the player may finger it here.
    func pickFinger(_ id: String, at point: CGPoint) {
        closeCardAtMark()
        fingering.pick(id, at: point, own: ownFingersShown, ownEditable: fingeringKeeping == .keeps && guitar.shown == nil)
    }

    /// A finger or «Убрать» chosen on the pad: the suggestion asked again around a fixed finger, or the player's own
    /// fingering changed.
    func chooseOnPad(_ finger: Int?) {
        let own = ownFingersShown
        switch fingering.choose(finger, own: own) {
        case .askAgain:
            if let passage = fingering.passage { Task { await askFingering(passage) } }
        case .own(let change):
            penModel.setFingers(change) { [weak self] made in
                guard let self else { return }
                // Nothing changed in the queue's turn: the page is told what it takes, as after a render.
                guard let made else {
                    Task { await self.sendFingeringNow() }
                    return
                }
                // The player's own fingers in the passage are its conditions too.
                guard let passage = self.fingering.passage, !made.notes.isDisjoint(with: passage.notes) else { return }
                Task { await self.askFingering(passage) }
            }
        case nil:
            break
        }
    }

    /// Sets the player's own fingers as `change` says (`fingering.remove` for each finger taken away, then one
    /// `fingering.set` with the list, the last call drawing the marks), engraves the notes again with them and saves the
    /// project (`PenScore`: the Pen's Undo and Redo send their steps here).
    func changeFingers(_ change: FingerChange) async {
        guard let piece else { return }
        let set = change.set
        for (index, id) in change.removed.enumerated() {
            await marksModel.changeMarks(piece.id, .fingeringRemove, ["noteId": id], draws: set.isEmpty && index == change.removed.count - 1)
        }
        if !set.isEmpty { await marksModel.changeMarks(piece.id, .fingeringSet, ["fingers": set.map(\.fields)], draws: true) }
        await engraveScore()
        if let file = piece.file { try? await ProjectFiles.save(piece: piece.id, to: file) }
    }

    /// The page told after each render and as the suggestion or the Pen changes: whether a notehead takes a tap for the
    /// pad (a suggestion open; the Pen on where the player's own fingers can be set), and where the ways differ. A
    /// suggestion for other semitones or under a guitar version goes first.
    func sendFingeringNow() async {
        if let passage = fingering.passage, passage.semitones != semitonesShown || guitar.shown != nil {
            closeFingering()
            return
        }
        let own = ownFingersShown
        let heads = fingering.passage != nil || (penModel.penOn && fingeringKeeping == .keeps && guitar.shown == nil)
        await scorePage.send(.fingering, ["notes": heads, "differ": fingering.differ(own: own)])
    }

    /// The suggested fingers the notes are engraved with: the way shown's, but where the player's own show.
    var fingersEngraved: [FingerPick] {
        fingering.shown(own: ownFingersShown)
    }

    /// «Моя рука» changed in Settings: an open suggestion is worked out again for it.
    func handChanged() {
        guard let passage = fingering.passage else { return }
        Task { await askFingering(passage) }
    }
}
