import Foundation

/// The score whose fingers are the musician's to change (`FingerChanges`): ScoreController is it.
@MainActor
protocol FingerScore: AnyObject {
    /// The musician's own fingers as the marks have them now, by note id.
    var ownFingers: [String: Int] { get }
    /// Sets them as the change says, kept in the project, and draws them.
    func changeFingers(_ change: FingerChange) async
}

/// The changes of the musician's own digits, one after another, each made against the fingers the one before left. They are
/// taken back by their own «Отменить» alone, never by the stylus's «назад» (behavior.md, 4.11.9), so they are no steps of the pen's.
@MainActor
final class FingerChanges {
    private let queue = InkQueue()

    /// Changes the fingers of `score` as `wanted` asks; `made` gets the change once it is set, or nil when it would change
    /// nothing then or music-core did not take it.
    func set(_ wanted: FingerChange, on score: FingerScore?, then made: @escaping @MainActor (FingerChange?) -> Void) {
        queue.then { [weak score] in
            guard let score else { return }
            let before = score.ownFingers
            let change = FingerChange(setting: wanted.setting, from: before)
            guard !change.isEmpty else { return made(nil) }
            await score.changeFingers(change)
            made(score.ownFingers == before ? nil : change)
        }
    }

    /// Puts back the fingers `change` changed, while its notes have still the ones it set, and says so by `taken`.
    func takeBack(_ change: FingerChange, on score: FingerScore?, then taken: @escaping @MainActor () -> Void = {}) {
        queue.then { [weak score] in
            guard let score, change.notes.allSatisfy({ score.ownFingers[$0] == change.after[$0] }) else { return }
            await score.changeFingers(change.reversed)
            taken()
        }
    }
}

/// A change of the player's own fingering (v1.10, the fingering spec items 2–4): the notes it touched, each with its finger
/// before and after (none where the note had none), so its «Отменить» puts the fingers back.
struct FingerChange: Equatable, Sendable {
    var before: [String: Int] = [:]
    var after: [String: Int] = [:]
    var notes: Set<String> = []

    /// The fingers `after` given the notes, which had `fingers` before (the player's own, by note id).
    init(setting after: [String: Int?], from fingers: [String: Int]) {
        notes = Set(after.keys)
        self.before = fingers.filter { after.keys.contains($0.key) }
        self.after = after.compactMapValues { $0 }
    }

    init() {}

    var isEmpty: Bool { notes.isEmpty || before == after }

    /// The change taken back: the fingers as they were before it.
    var reversed: FingerChange {
        var back = self
        back.before = after
        back.after = before
        return back
    }

    /// What it asks for, by note: the finger after, nil where it takes the finger away; made again against the fingers as
    /// they are when its turn comes (`FingerChanges.set`).
    var setting: [String: Int?] { Dictionary(uniqueKeysWithValues: notes.map { ($0, after[$0]) }) }

    /// The notes whose finger the change takes away, in order.
    var removed: [String] { notes.subtracting(after.keys).sorted() }

    /// The fingers it sets, in note order: one `fingering.set` with "fingers", one change of the marks.
    var set: [FingerPick] { after.sorted { $0.key < $1.key }.map { FingerPick(noteId: $0.key, finger: $0.value) } }
}
