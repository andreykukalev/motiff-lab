import SwiftUI

/// Piano fingering on the score (ADR 0039 with its note of 22 Dec 2026; 2.0 stage 3, canvas B-92, O-01, B-93): the
/// suggestion asked for the chosen place («Подсказка пальцев», `fingering.suggest`, both hands, the hand size this iPad
/// keeps), the way chosen, the fingers the musician pinned while it shows (each a condition the rest is worked out again
/// around), the fingers' tool of the pencil and the note picked for a digit of the 1–5 row. The digits are a layer the
/// page draws over the notes, never engraved (`ScoreController.sendFingeringNow`): the musician's own in their hand, a
/// suggestion's printed in the app's frame and only at the way's points (`FingeringAnswer.Finger.key`). Nothing here is
/// saved: «Оставить как свои» and the tool make the musician's own fingering through the controller (`fingering.set`,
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

    /// The fingers a digit names: 1, the thumb, to 5 (music-core's `fingering.set` takes no other).
    static let fingers = 1...5

    /// What takes a notehead's tap for a digit: the pencil's fingers' tool (B-93: the musician's own digits), or
    /// «Закрепить свой палец» of an open suggestion (B-92: a finger pinned, the rest worked out again around it).
    enum Taking: Equatable, Sendable {
        case tool, pinning
    }

    /// The note picked for a digit of the 1–5 row: the note, its finger now (nil for none) and whether «Убрать цифру»
    /// takes something away.
    struct Picked: Equatable {
        let noteId: String
        let finger: Int?
        let removable: Bool
    }

    /// What a digit chosen does: ask again with the fingers pinned, or change the musician's own fingering.
    enum DigitChoice: Equatable {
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
    /// What takes a notehead's tap now; nil while nothing does.
    @Published private(set) var taking: Taking?
    @Published private(set) var picked: Picked?
    /// The toast after «Оставить», with «Отменить», for a while (`SelectionModel.toastSeconds`, as the selection's); nil
    /// while none shows.
    @Published private(set) var kept: Kept?

    /// A suggestion just kept: the change it made, which the toast's «Отменить» takes back.
    struct Kept: Equatable {
        let change: FingerChange
        var id = UUID()
    }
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
        take(nil)
        kept = nil
    }

    /// The card opens for `passage` (another passage drops the fingers fixed for the last one) and the call to ask:
    /// with the fingers fixed so far, for the hand kept on this iPad now.
    func ask(for passage: Passage) -> Ask {
        if self.passage != passage {
            suggestion = nil
            picked = nil
        }
        self.passage = passage
        asking = true
        asked += 1
        let fields = Self.request(passage, hand: HandSize.saved(in: defaults), fixed: suggestion?.fixed ?? [:])
        return Ask(request: facadeRequest(fields), number: asked)
    }

    /// music-core's answer to `ask`: the suggestion shown, its way kept where it still came out; true when
    /// what the page shows changed. On a refusal the suggestion before it stays; an answer to an older call, or
    /// one after the card closed, is left.
    func answered(_ answer: PieceCore.Answer<FingeringAnswer>, to ask: Ask) -> Bool {
        guard ask.number == asked, passage != nil else { return false }
        asking = false
        guard let value = answer.value else { return false }
        let before = suggestion
        let strategy = before.map(\.strategy).flatMap { kept in value.strategies.contains(where: { $0.strategy == kept }) ? kept : nil }
        suggestion = Suggestion(answer: value, strategy: strategy ?? value.strategies.first?.strategy ?? "", fixed: before?.fixed ?? [:])
        return suggestion != before
    }

    /// Another way shown; true when it is another.
    func choose(_ strategy: String) -> Bool {
        guard let before = suggestion, before.way?.strategy != strategy, before.answer.strategies.contains(where: { $0.strategy == strategy }) else { return false }
        suggestion?.strategy = strategy
        return true
    }

    /// The suggestion closed («Убрать», its panel closed, the notes changed): true when a suggestion was on the page.
    /// A finger being pinned goes with it; the pencil's tool stays.
    func close() -> Bool {
        let shown = suggestion != nil
        passage = nil
        suggestion = nil
        asking = false
        if taking == .pinning { take(nil) }
        asked += 1
        return shown
    }

    /// The suggestion's digits the page draws: the way's at its points (`key`: where a hand starts, shifts, passes the
    /// thumb, crosses over or stretches; brief 4.10.22) and where the musician pinned a finger, but never where their
    /// own finger shows (`own`, none in another key, where they are not on the page).
    func shown(own: [String: Int]) -> [FingerPick] {
        let fixed = suggestion?.fixed ?? [:]
        return (suggestion?.way?.fingers ?? []).filter { own[$0.noteId] == nil && ($0.key || fixed[$0.noteId] != nil) }
            .map { FingerPick(noteId: $0.noteId, finger: $0.finger) }
    }

    /// The musician's own digits in the passage, in the order of its notes: what O-01's line «Ваши цифры не тронуты»
    /// shows; none while they have none there, and then no word about them.
    var ownInPassage: [Int] {
        (suggestion?.way?.fingers ?? []).filter(\.own).map(\.finger)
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

    /// The pencil's fingers' tool turned on or off, or a finger of the suggestion begun or stopped being pinned: what
    /// takes a notehead's tap now. The note picked is let go.
    func take(_ taking: Taking?) {
        self.taking = taking
        picked = nil
    }

    /// A notehead tapped (`id`): the note waits for its digit, where the tool may set the musician's own finger there
    /// (`ownEditable`) or a finger is being pinned on a note of the suggestion's passage without one of their own; false
    /// otherwise. `own`: the musician's fingers shown.
    @discardableResult
    func pick(_ id: String, own: [String: Int], ownEditable: Bool) -> Bool {
        switch taking {
        case .tool where ownEditable:
            picked = Picked(noteId: id, finger: own[id], removable: own[id] != nil)
        case .pinning where passage?.notes.contains(id) == true && own[id] == nil:
            let fixed = suggestion?.fixed[id]
            picked = Picked(noteId: id, finger: fixed ?? suggestion?.way?.fingers.first { $0.noteId == id }?.finger, removable: fixed != nil)
        default:
            return false
        }
        return true
    }

    /// A finger (1–5) or «Убрать цифру» (nil) chosen for the note picked, which is let go: with the tool a change of the
    /// musician's own fingering (`own`, theirs now); while pinning, the finger pinned (or a pinned one let go) and the
    /// rest asked again. Nil when nothing changes.
    func choose(_ finger: Int?, own: [String: Int]) -> DigitChoice? {
        guard let picked else { return nil }
        self.picked = nil
        switch taking {
        case .tool:
            guard finger != own[picked.noteId] else { return nil }
            return .own(FingerChange(setting: [picked.noteId: finger], from: own))
        case .pinning:
            guard suggestion != nil, finger != suggestion?.fixed[picked.noteId] else { return nil }
            suggestion?.fixed[picked.noteId] = finger
            return .askAgain
        case nil:
            return nil
        }
    }

    /// Shows the line after «Оставить как свои», with its «Отменить», for a while.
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
}

/// ScoreController's part of the fingering: the suggestion asked, the digits sent to the page's layer, the 1–5 row's
/// choices, the musician's own fingering changed through music-core.
extension ScoreController {
    /// What «Оставить как свои» does on the notes shown (`FingeringModel.Keeping`).
    var fingeringKeeping: FingeringModel.Keeping {
        if piece?.draft != nil { return .draft }
        if piece?.shownOnly != false { return .shownOnly }
        return semitonesShown == 0 ? .keeps : .otherKey
    }

    /// The musician's own fingers as the marks have them (`PenScore`: a change of them is made against these).
    var ownFingers: [String: Int] { marksModel.marks.fingers }

    /// The musician's own fingers on the page: none in another key, where they belong to the written notes (the 1.10
    /// plan's decision 5).
    var ownFingersShown: [String: Int] {
        semitonesShown == 0 ? ownFingers : [:]
    }

    /// «Подсказка пальцев» for the chosen place: music-core works the fingers out for its notes, off the main thread.
    /// Nothing without a place or notes in it.
    func suggestFingering() {
        guard let selection = selectionModel.selection, !selection.noteIds.isEmpty else { return closeFingering() }
        let passage = FingeringModel.Passage(onset: selection.onset, end: selection.end, notes: Set(selection.noteIds), keeping: fingeringKeeping, semitones: semitonesShown)
        Task { await askFingering(passage) }
    }

    /// Asks music-core for the passage's fingers, with those pinned so far, on the core's thread; the page is told the
    /// digits when the suggestion shown changed. No note is engraved again.
    private func askFingering(_ passage: FingeringModel.Passage) async {
        guard let piece else { return }
        let ask = fingering.ask(for: passage)
        let answer = await PieceCore(piece: piece.id).fingeringSuggest(ask.request)
        guard self.piece?.id == piece.id, fingering.answered(answer, to: ask) else { return }
        await sendFingeringNow()
    }

    /// Another way chosen: its digits drawn.
    func chooseFingering(_ strategy: String) {
        guard fingering.choose(strategy) else { return }
        Task { await sendFingeringNow() }
    }

    /// «Убрать», the panel closed, or a view where it no longer belongs: the suggested digits go.
    func closeFingering() {
        _ = fingering.close()
        Task { await sendFingeringNow() }
    }

    /// «Оставить как свои» (off while it would change nothing): the digits shown become the musician's own, one change
    /// of the marks and one step of the Pen's history, made in the Pen's queue; the line with «Отменить» says so.
    func keepFingering() {
        guard let change = fingering.keep(own: ownFingersShown) else { return }
        _ = fingering.close()
        penModel.setFingers(change) { [weak self] made in
            guard let self else { return }
            // Nothing changed in the queue's turn (a change before it set the same): the suggested digits still go.
            guard let made else {
                Task { await self.sendFingeringNow() }
                return
            }
            self.fingering.showKept(made)
        }
    }

    /// «Отменить» after «Оставить как свои»: the Pen's Undo of that step, while it is still the Pen's last.
    func undoKeptFingering() {
        guard let kept = fingering.closeKept() else { return }
        penModel.undo(fingers: kept)
    }

    /// The pencil's fingers' tool turned on or off, or «Закрепить свой палец» of the open suggestion: the page takes a
    /// notehead's tap for the 1–5 row, or no longer does.
    func takeFingers(_ taking: FingeringModel.Taking?) {
        guard fingering.taking != taking else { return }
        fingering.take(taking)
        Task { await sendFingeringNow() }
    }

    /// A notehead tapped while the page takes them (`PageEvent.finger`): the note waits for its digit, ringed.
    func pickFinger(_ id: String) {
        guard fingering.pick(id, own: ownFingersShown, ownEditable: fingeringKeeping == .keeps) else { return }
        Task { await sendFingeringNow() }
    }

    /// A finger or «Убрать цифру» chosen in the 1–5 row: the suggestion asked again around a pinned finger, or the
    /// musician's own fingering changed.
    func chooseFinger(_ finger: Int?) {
        let own = ownFingersShown
        switch fingering.choose(finger, own: own) {
        case .askAgain:
            if let passage = fingering.passage { Task { await askFingering(passage) } }
        case .own(let change):
            penModel.setFingers(change) { [weak self] made in
                guard let self else { return }
                // The musician's own fingers in the passage are its conditions too.
                guard let made, let passage = self.fingering.passage, !made.notes.isDisjoint(with: passage.notes) else { return }
                Task { await self.askFingering(passage) }
            }
        case nil:
            break
        }
        Task { await sendFingeringNow() }
    }

    /// Sets the musician's own fingers as `change` says (`fingering.remove` for each finger taken away, then one
    /// `fingering.set` with the list), tells the page, which draws them over the notes as they are, and saves the project
    /// (`PenScore`: the Pen's Undo and Redo send their steps here). Changes the marks' fingers.
    func changeFingers(_ change: FingerChange) async {
        guard let piece else { return }
        let set = change.set
        for (index, id) in change.removed.enumerated() {
            await marksModel.changeMarks(piece.id, .fingeringRemove, ["noteId": id], draws: set.isEmpty && index == change.removed.count - 1)
        }
        if !set.isEmpty { await marksModel.changeMarks(piece.id, .fingeringSet, ["fingers": set.map(\.fields)], draws: true) }
        await sendFingeringNow()
        if let file = piece.file { try? await ProjectFiles.save(piece: piece.id, to: file) }
    }

    /// The page told after each render and as the fingers, the suggestion or the tool change: the musician's own digits
    /// and the suggested ones to draw over the notes, where the ways differ, whether a notehead takes a tap for the 1–5
    /// row, and the note picked. A suggestion for other semitones goes first.
    func sendFingeringNow() async {
        if let passage = fingering.passage, passage.semitones != semitonesShown {
            closeFingering()
            return
        }
        let own = ownFingersShown
        func texts(_ fingers: [FingerPick]) -> [[String: Any]] { fingers.map { ["id": $0.noteId, "text": String($0.finger)] } }
        await scorePage.send(.fingering, [
            "notes": fingering.taking != nil,
            "own": texts(own.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value) }),
            "suggested": texts(fingering.shown(own: own)),
            "differ": fingering.differ(own: own),
            "picked": fingering.picked?.noteId as Any? ?? NSNull(),
        ] as [String: Any])
    }
}
