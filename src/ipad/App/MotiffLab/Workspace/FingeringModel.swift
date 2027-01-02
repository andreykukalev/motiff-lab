import SwiftUI

/// Piano fingering on the score (ADR 0039 with its note of 22 Dec 2026; canvas IN-29, IN-30, B-93): the suggestion asked for
/// the musician's place or the piece (`fingering.suggest`, both hands, the hand size this iPad keeps), the way chosen, what takes a notehead's
/// tap (the pencil's fingers' tool, or «Пальцы» open) and the note picked for a digit of the 1–5 row. The digits are a layer the
/// page draws over the notes, never engraved (`ScoreFingering.sendNow`): the musician's own in their hand, a
/// suggestion's printed as an edition prints them and only at the way's points (`FingeringAnswer.Finger.key`). Whether the
/// suggested ones show is the reading help's (`ReadingHelpModel.fingersShown`). Nothing here is saved: a digit chosen becomes
/// the musician's own through the controller (`fingering.set`, `fingering.remove`). Free (on the device).
@MainActor
final class FingeringModel: ObservableObject {
    /// Whether the musician's own digits are set here: on the piece's own notes as written; not in a draft (no marks without a
    /// format change, the 1.10 plan) nor on notes only shown over the piece; in another key the player's
    /// fingers belong to the written notes, so the draft in this key is saved first (the plan's decision 5).
    enum Keeping: Equatable, Sendable {
        case keeps, draft, shownOnly, otherKey, tried

        /// The line that says why they are not; nil where they are.
        var why: String? {
            switch self {
            case .keeps: nil
            case .draft: "fingering.inDraft"
            case .shownOnly: "fingering.onlyShown"
            case .otherKey: "fingering.otherKey"
            case .tried: "polkaTry.inPlace"
            }
        }
    }

    /// What a suggestion is asked for: the musician's place, or the whole piece (nil), whether own digits are set there and the semitones shown.
    struct Passage: Equatable, Sendable {
        struct Place: Equatable, Sendable {
            let onset: Double
            let end: Double
            let notes: Set<String>
        }

        let place: Place?
        let keeping: Keeping
        let semitones: Int

        /// Whether the note `id` is of it.
        func holds(_ id: String) -> Bool { place?.notes.contains(id) ?? true }
    }

    /// The fingers a digit names: 1, the thumb, to 5 (music-core's `fingering.set` takes no other).
    static let fingers = 1...5

    /// What takes a notehead's tap for a digit of the musician's own: the pencil's fingers' tool (B-93), anywhere in the piece, or
    /// «Пальцы» of «Помощь в чтении» open (IN-29), in its place.
    enum Taking: Equatable, Sendable {
        case tool, panel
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

    /// The passage fingers are asked for; nil while none are wanted.
    @Published private(set) var passage: Passage?
    /// What music-core answered for it; nil until it did.
    @Published private(set) var suggestion: FingeringAnswer?
    /// The way the musician chose, for every place until they leave the piece; nil before they did, and the first answered shows.
    @Published private(set) var strategy: String?
    /// What takes a notehead's tap now; nil while nothing does.
    @Published private(set) var taking: Taking?
    @Published private(set) var picked: Picked?
    /// The digits the musician set or took away with the pencil's tool since it was taken, the last one last: what the
    /// capsule's «Отменить» takes back, one at a time (`undoneDigit`).
    @Published private(set) var digits: [FingerChange] = []
    private var toolOn = false
    private var panelOpen = false
    private var asked = 0
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// `fingering.suggest`'s fields for a passage: its span or the whole piece, the hand this iPad keeps and the semitones
    /// shown; both hands and every way, music-core's defaults, around the digits the musician wrote.
    static func request(_ passage: Passage, hand: HandSize) -> [String: Any] {
        var fields: [String: Any] = ["handSize": hand.rawValue]
        if let place = passage.place { fields["span"] = ["onset": Int(place.onset), "end": Int(place.end)] } else { fields["whole"] = true }
        return KeyChoice.fields(fields, moved: passage.semitones)
    }

    /// Another piece, or a view shown over it: nothing of the last one's, but the panel open stays open.
    func open() {
        close()
        strategy = nil
        picked = nil
        take(tool: false)
    }

    // MARK: - The suggestion

    /// The call to ask for `passage`, for the hand kept on this iPad now; another passage drops the last one's suggestion.
    func ask(for passage: Passage) -> Ask {
        if self.passage != passage {
            suggestion = nil
            picked = nil
        }
        self.passage = passage
        asked += 1
        return Ask(request: facadeRequest(Self.request(passage, hand: HandSize.saved(in: defaults))), number: asked)
    }

    /// music-core's answer to `ask`: the suggestion shown; true when it changed. On a refusal the one for the same passage before it
    /// stays; an answer to an older call, or one after `close`, is left.
    func answered(_ answer: PieceCore.Answer<FingeringAnswer>, to ask: Ask) -> Bool {
        guard ask.number == asked, passage != nil, let value = answer.value, value != suggestion else { return false }
        suggestion = value
        return true
    }

    /// No fingers are wanted, or the notes changed: the suggestion goes, and a note picked in the panel with it. The way chosen and the pencil's tool stay.
    func close() {
        passage = nil
        suggestion = nil
        if taking == .panel { picked = nil }
        asked += 1
    }

    /// The ways to choose from, in music-core's order: those that move the hand less or more. «По фразам» is none of them (IN-29),
    /// and two that draw the same digits (`own`: the musician's, where none is drawn) are one.
    func ways(own: [String: Int]) -> [FingeringAnswer.Way] {
        let offered = (suggestion?.strategies ?? []).filter { $0.strategy != "phrases" }
        guard let first = offered.first else { return [] }
        return offered.allSatisfy { Self.drawn($0, own: own) == Self.drawn(first, own: own) } ? [first] : offered
    }

    /// The way whose digits show: the one chosen, else the first.
    func way(own: [String: Int]) -> FingeringAnswer.Way? {
        let ways = ways(own: own)
        return ways.first { $0.strategy == strategy } ?? ways.first
    }

    func choose(way strategy: String) {
        self.strategy = strategy
    }

    /// The suggestion's digits the page draws: the way's at its points, but never where the musician's
    /// own finger shows (`own`, none in another key, where they are not on the page).
    func shown(own: [String: Int]) -> [FingerPick] {
        way(own: own).map { Self.drawn($0, own: own) } ?? []
    }

    /// The digits of `way` at its points (`key`: where a hand starts, shifts, passes the thumb, crosses over or stretches; brief 4.10.22).
    private static func drawn(_ way: FingeringAnswer.Way, own: [String: Int]) -> [FingerPick] {
        way.fingers.filter { $0.key && own[$0.noteId] == nil }.map { FingerPick(noteId: $0.noteId, finger: $0.finger) }
    }

    // MARK: - A digit of the musician's own

    /// The pencil's fingers' tool turned on or off. Changes `taking`.
    func take(tool: Bool) {
        toolOn = tool
        settle()
    }

    /// «Пальцы» opened (behind the notes too) or closed. Changes `taking`.
    func show(panel: Bool) {
        panelOpen = panel
        settle()
    }

    /// What takes a notehead's tap follows the tool and the panel; as it changes, the note picked is let go, and the tool's digits are no longer its to take back.
    private func settle() {
        let now: Taking? = toolOn ? .tool : panelOpen ? .panel : nil
        guard now != taking else { return }
        taking = now
        picked = nil
        digits = []
    }

    /// A notehead tapped (`id`): the note waits for its digit where one can be set (`canPick`), else false. `own`: the musician's
    /// fingers shown; `suggested`: whether the suggestion's are in the notes, one of which may be the note's now.
    @discardableResult
    func pick(_ id: String, own: [String: Int], ownEditable: Bool, suggested: Bool) -> Bool {
        guard canPick(id, ownEditable: ownEditable) else { return false }
        let printed = suggested ? shown(own: own).first { $0.noteId == id }?.finger : nil
        picked = Picked(noteId: id, finger: own[id] ?? printed, removable: own[id] != nil)
        return true
    }

    /// Whether the note `id` can wait for a digit now: `ownEditable` (`Keeping.keeps`), and in the panel only the notes the suggestion is of.
    func canPick(_ id: String, ownEditable: Bool) -> Bool {
        switch taking {
        case .tool: ownEditable
        case .panel: ownEditable && passage?.holds(id) == true
        case nil: false
        }
    }

    /// A finger (1–5) or «Убрать цифру» (nil) chosen for the note picked, which is let go: the change of the
    /// musician's own fingering (`own`, theirs now); nil when nothing changes.
    func choose(_ finger: Int?, own: [String: Int]) -> FingerChange? {
        guard let picked else { return nil }
        self.picked = nil
        return finger == own[picked.noteId] ? nil : FingerChange(setting: [picked.noteId: finger], from: own)
    }

    /// `change` of the musician's own digits is made: with the pencil's tool the capsule's «Отменить» can take it back.
    func noteDigit(_ change: FingerChange) {
        if taking == .tool { digits.append(change) }
    }

    /// «Отменить» of the pencil's capsule: the tool's last change, which is no longer its to take back; nil with none.
    func undoneDigit() -> FingerChange? {
        digits.popLast()
    }
}
