import SwiftUI

/// Piano fingering on the score (ADR 0039 with its note of 22 Dec 2026; canvas IN-05…IN-11, IN-29, IN-30, B-93): the
/// suggestion asked for the chosen place («Пальцы» of «Помощь в чтении», `fingering.suggest`, both hands, the hand size this
/// iPad keeps), the way chosen, whether its digits show («Показывать подсказку»), what takes a tap for a digit of the 1–5 row
/// and the note picked for it. The digits are a layer the page draws over the notes, never engraved
/// (`ScoreFingering.sendNow`): the musician's own in their hand, a suggestion's printed in the app's colour and only at the
/// way's points (`FingeringAnswer.Finger.key`). Nothing here is saved: «Сделать моими», a digit changed and the tool make the
/// musician's own fingering through the controller (`fingering.set`, `fingering.remove`). Free (on the device).
@MainActor
final class FingeringModel: ObservableObject {
    /// Whether «Сделать моими» keeps the suggestion here: on the piece's own notes as written; a draft (no marks without a
    /// format change, the 1.10 plan) and notes only shown over the piece show it alone; in another key the player's
    /// fingers belong to the written notes, so the draft in this key is saved first (the plan's decision 5).
    enum Keeping: Equatable, Sendable {
        case keeps, draft, shownOnly, otherKey

        /// Why the suggestion cannot be made the musician's; nil where it keeps.
        var why: String? {
            switch self {
            case .keeps: nil
            case .draft: "fingering.inDraft"
            case .shownOnly: "fingering.onlyShown"
            case .otherKey: "fingering.otherKey"
            }
        }
    }

    /// The passage a suggestion is asked for: its span, its notes, what «Сделать моими» does there and the semitones shown.
    struct Passage: Equatable, Sendable {
        let onset: Double
        let end: Double
        let notes: Set<String>
        let keeping: Keeping
        let semitones: Int
    }

    /// What music-core answered for the passage and the way shown.
    struct Suggestion: Equatable, Sendable {
        var answer: FingeringAnswer
        var strategy: String

        /// The way shown: the one chosen, else the first answered.
        var way: FingeringAnswer.Way? { answer.strategies.first { $0.strategy == strategy } ?? answer.strategies.first }
    }

    /// The fingers a digit names: 1, the thumb, to 5 (music-core's `fingering.set` takes no other).
    static let fingers = 1...5

    /// What takes a tap for a digit: the pencil's fingers' tool, which takes a notehead's (B-93), or «Пальцы» of the open
    /// panel, which takes a digit's (IN-29: «Нужна одна цифра? Коснитесь её в нотах.»). The tool goes first.
    enum Taking: Equatable, Sendable {
        case tool, hint
    }

    /// The note picked for a digit of the 1–5 row: the note, its finger now (nil for none) and whether «Убрать цифру»
    /// takes something away.
    struct Picked: Equatable {
        let noteId: String
        let finger: Int?
        let removable: Bool
    }

    /// A call asked: its request and its number; an answer to an older one is left (`answered`).
    struct Ask: Sendable {
        let request: String
        let number: Int
    }

    /// The passage the suggestion is for; nil while there is none.
    @Published private(set) var passage: Passage?
    /// The suggestion for it; nil until music-core answered.
    @Published private(set) var suggestion: Suggestion?
    /// Whether a call is under way.
    @Published private(set) var asking = false
    /// What takes a tap for a digit now; nil while nothing does.
    @Published private(set) var taking: Taking?
    @Published private(set) var picked: Picked?
    /// «Показывать подсказку» as the musician left it, for every place of the piece.
    @Published private var wanted = true
    /// «Сделать моими» took the suggestion's digits off the notes, for this place: they are the musician's there.
    @Published private var taken = false
    /// The change «Сделать моими» made last in this place, which «Вернуть» under it takes back; nil once a digit of it is
    /// another.
    @Published private(set) var kept: FingerChange?
    /// The digits the musician set or took away with the pencil's tool since it was taken, the last one last: what the
    /// capsule's «Отменить» takes back, one at a time (`undoneDigit`).
    @Published private(set) var digits: [FingerChange] = []
    /// «Пальцы» of «Помощь в чтении» is open, before the notes or behind them.
    private(set) var panelOpen = false
    private var asked = 0
    private let defaults: UserDefaults

    /// Whether the suggestion's digits show in the notes: «Показывать подсказку».
    var hintOn: Bool { wanted && !taken }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// `fingering.suggest`'s fields for a passage: its span, the hand this iPad keeps and the semitones shown; both hands and
    /// every way, music-core's defaults. The musician's own fingers there are its conditions already.
    static func request(_ passage: Passage, hand: HandSize) -> [String: Any] {
        KeyChoice.fields(["span": ["onset": Int(passage.onset), "end": Int(passage.end)], "handSize": hand.rawValue], moved: passage.semitones)
    }

    /// Another piece, or a view shown over it: nothing of the last one's.
    func open() {
        _ = close()
        take(tool: false)
        wanted = true
    }

    /// The call to ask for `passage`, for the hand kept on this iPad now. Another passage drops what was the last one's.
    func ask(for passage: Passage) -> Ask {
        if self.passage != passage { leave() }
        self.passage = passage
        asking = true
        asked += 1
        return Ask(request: facadeRequest(Self.request(passage, hand: HandSize.saved(in: defaults))), number: asked)
    }

    /// Drops the last passage's suggestion, the note picked in it and what «Сделать моими» did there.
    private func leave() {
        suggestion = nil
        if taking == .hint { picked = nil }
        kept = nil
        taken = false
    }

    /// music-core's answer to `ask`: the suggestion shown, its way kept where it still came out; true when
    /// what the page shows changed. On a refusal the suggestion before it stays; an answer to an older call, or
    /// one after the suggestion closed, is left.
    func answered(_ answer: PieceCore.Answer<FingeringAnswer>, to ask: Ask) -> Bool {
        guard ask.number == asked, passage != nil else { return false }
        asking = false
        guard let value = answer.value else { return false }
        let before = suggestion
        let strategy = before.map(\.strategy).flatMap { kept in value.strategies.contains(where: { $0.strategy == kept }) ? kept : nil }
        suggestion = Suggestion(answer: value, strategy: strategy ?? value.strategies.first?.strategy ?? "")
        return suggestion != before
    }

    /// Another way shown; true when it is another.
    func choose(_ strategy: String) -> Bool {
        guard let before = suggestion, before.way?.strategy != strategy, before.answer.strategies.contains(where: { $0.strategy == strategy }) else { return false }
        suggestion?.strategy = strategy
        return true
    }

    /// «Показывать подсказку» turned. On, the suggestion is asked again by the caller, around the digits that are the
    /// musician's by now.
    func show(hint on: Bool) {
        wanted = on
        taken = false
        if taking == .hint { picked = nil }
    }

    /// The suggestion closed (another place, the notes changed): true when a suggestion was there.
    func close() -> Bool {
        let shown = suggestion != nil
        passage = nil
        leave()
        asking = false
        asked += 1
        return shown
    }

    /// The suggestion's digits the page draws: the way's at its points (`key`: where a hand starts, shifts, passes the
    /// thumb, crosses over or stretches; brief 4.10.22), but never where the musician's own finger shows (`own`, none in
    /// another key, where they are not on the page); none while «Показывать подсказку» is off.
    func shown(own: [String: Int]) -> [FingerPick] {
        guard hintOn else { return [] }
        return (suggestion?.way?.fingers ?? []).filter { $0.key && own[$0.noteId] == nil }.map { FingerPick(noteId: $0.noteId, finger: $0.finger) }
    }

    /// How many notes of the passage have a finger of the musician's own (`own`).
    func ownCount(_ own: [String: Int]) -> Int {
        own.keys.filter { passage?.notes.contains($0) == true }.count
    }

    /// The notes whose digit takes a tap: the passage's with a digit shown, while the panel's «Пальцы» takes them and the
    /// musician's fingers can be set there (`ownEditable`).
    func tappable(own: [String: Int], ownEditable: Bool) -> [String] {
        guard taking == .hint, ownEditable, let passage else { return [] }
        return (shown(own: own).map(\.noteId) + own.keys.filter(passage.notes.contains)).sorted()
    }

    /// «Сделать моими»: the digits shown as the musician's own (`own` before), one change; nil where they cannot be here or
    /// it would change nothing (no digit shown is not theirs yet).
    func keep(own: [String: Int]) -> FingerChange? {
        guard passage?.keeping == .keeps else { return nil }
        let fingers = Dictionary(shown(own: own).map { ($0.noteId, Optional($0.finger)) }) { first, _ in first }
        let change = FingerChange(setting: fingers, from: own)
        return change.isEmpty ? nil : change
    }

    /// The pencil's fingers' tool taken or put away: what takes a tap for a digit now. The note picked is let go.
    func take(tool: Bool) {
        takes(tool ? .tool : panelOpen ? .hint : nil)
        if !digits.isEmpty { digits = [] }
    }

    /// «Пальцы» of «Помощь в чтении» opened or closed: while it is open a tap on a digit picks its note, unless the pencil's
    /// tool takes the taps. The suggestion stays in the notes as it closes.
    func show(panel: Bool) {
        panelOpen = panel
        if taking != .tool { takes(panel ? .hint : nil) }
    }

    private func takes(_ next: Taking?) {
        taking = next
        picked = nil
    }

    /// A note tapped (`id`), its head with the tool or its digit with the panel: it waits for its digit (`canPick`); false
    /// where it cannot. `own`: the musician's fingers shown.
    @discardableResult
    func pick(_ id: String, own: [String: Int], ownEditable: Bool) -> Bool {
        guard canPick(id, own: own, ownEditable: ownEditable) else { return false }
        let suggested = taking == .hint ? shown(own: own).first { $0.noteId == id }?.finger : nil
        picked = Picked(noteId: id, finger: own[id] ?? suggested, removable: own[id] != nil)
        return true
    }

    /// Whether the note `id` can wait for a digit now: any with the tool, one with a digit with the panel (`tappable`), where
    /// the musician's own fingers can be set (`ownEditable`).
    func canPick(_ id: String, own: [String: Int], ownEditable: Bool) -> Bool {
        switch taking {
        case .tool: ownEditable
        case .hint: tappable(own: own, ownEditable: ownEditable).contains(id)
        case nil: false
        }
    }

    /// A finger (1–5) or «Убрать цифру» (nil) chosen for the note picked, which is let go: the change of the musician's own
    /// fingering (`own`, theirs now); nil when it changes nothing.
    func choose(_ finger: Int?, own: [String: Int]) -> FingerChange? {
        guard let picked else { return nil }
        self.picked = nil
        return finger == own[picked.noteId] ? nil : FingerChange(setting: [picked.noteId: finger], from: own)
    }

    /// «Сделать моими» made `change`: its digits are the musician's, and the suggestion is off here until they turn it on. Nothing
    /// more once another place was chosen meanwhile.
    func noteKept(_ change: FingerChange) {
        guard passage?.notes.isSuperset(of: change.notes) == true else { return }
        kept = change
        taken = true
    }

    /// «Вернуть»: the change to take back, with the suggestion on again; nil with none.
    func undoneKept() -> FingerChange? {
        defer { if kept != nil { (kept, taken) = (nil, false) } }
        return kept
    }

    /// The musician's own fingers changed otherwise: «Вернуть» goes once a digit it would take back is another.
    func ownChanged(_ change: FingerChange) {
        if kept?.notes.isDisjoint(with: change.notes) == false { kept = nil }
    }

    /// The pencil's tool made `change` of the musician's own digits: the capsule's «Отменить» can take it back.
    func noteDigit(_ change: FingerChange) {
        if taking == .tool { digits.append(change) }
    }

    /// «Отменить» of the pencil's capsule: the tool's last change, which is no longer its to take back; nil with none.
    func undoneDigit() -> FingerChange? {
        digits.popLast()
    }
}
