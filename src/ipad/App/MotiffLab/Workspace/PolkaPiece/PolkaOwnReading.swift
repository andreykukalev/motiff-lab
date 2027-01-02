import Combine
import Foundation

/// The musician's own sections, chords and key of the open piece (brief 4.6.4, 4.7.8; decision record 0046): their one owner on the screen, with the steps of
/// this opening taken back and done again. music-core keeps them in the piece and makes every change (`ownReading.edit`); the marking
/// (PolkaSectionMarking) and «Как устроена» (PolkaStructure) ask it here.
@MainActor
final class PolkaOwnReading: ObservableObject {
    /// In the piece's order; they never overlap, and between them there may be gaps.
    @Published private(set) var sections: [OwnReadingAnswer.Section] = []
    @Published private(set) var chords: [OwnReadingAnswer.Chord] = []
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false
    /// Counts the changes made, the key's and the chords' too.
    @Published private(set) var changes = 0
    /// A change music-core refused, in its words.
    var refused: (String) -> Void = { _ in }
    private let core: PieceCore
    private let player: Player
    private var done: [Step] = [] { didSet { canUndo = !done.isEmpty } }
    private var undone: [Step] = [] { didSet { canRedo = !undone.isEmpty } }
    private var asked: Task<Bool, Never>?

    /// A change: what the piece kept before it and after, as music-core wrote each.
    private struct Step {
        let before: [String: Any]
        let after: [String: Any]

        /// It with the chords `state` holds.
        func with(chordsOf state: [String: Any]) -> Step {
            func put(_ into: [String: Any]) -> [String: Any] { into.merging(["chords": state["chords"] ?? [Any]()]) { $1 } }
            return Step(before: put(before), after: put(after))
        }
    }

    init(piece: OpenPiece, player: Player) {
        core = PieceCore(piece: piece.id)
        self.player = player
    }

    func read() async {
        _ = await inTurn { own in
            guard let answer = await own.call(.ownReading, [:]) else { return false }
            own.take(answer)
            return true
        }
    }

    /// One change to the sections or the key (`ownReading.edit`'s fields), a step to take back; false where music-core refused it. Changes the
    /// sections or the key.
    @discardableResult
    func edit(_ change: [String: Any]) async -> Bool {
        await inTurn { own in
            guard let (answer, step) = await own.changed(change) else { return false }
            // It asked for what is there already: no step to take back.
            guard (step.before as NSDictionary) != (step.after as NSDictionary) else { return true }
            own.done.append(step)
            own.undone = []
            own.made(answer)
            return true
        }
    }

    /// A chord set or taken off (`ownReading.edit`'s "chord" or "clearChord"); false where music-core refused it. It is no step: the sheet of the chord gives the
    /// app's reading back itself, and «Отменить» of the sections' marking takes back what was marked. Those steps hold with the chords as they now are.
    /// Changes the chords.
    func editChord(_ change: [String: Any]) async -> Bool {
        await inTurn { own in
            guard let (answer, step) = await own.changed(change) else { return false }
            own.done = own.done.map { $0.with(chordsOf: step.after) }
            own.undone = own.undone.map { $0.with(chordsOf: step.after) }
            own.made(answer)
            return true
        }
    }

    private func changed(_ change: [String: Any]) async -> (answer: String, step: Step)? {
        guard let answer = await call(.ownReadingEdit, change), let step = Self.step(answer) else { return nil }
        return (answer, step)
    }

    private func made(_ answer: String) {
        take(answer)
        changes += 1
    }

    /// The last change taken back, or the one taken back last done again (`redo`). Changes the sections or the key.
    @discardableResult
    func step(redo: Bool) async -> Bool {
        await inTurn { own in
            guard let step = redo ? own.undone.last : own.done.last else { return false }
            guard let answer = await own.call(.ownReadingEdit, ["restore": redo ? step.after : step.before, "expected": redo ? step.before : step.after]) else { return false }
            if redo { own.done.append(own.undone.removeLast()) } else { own.undone.append(own.done.removeLast()) }
            own.made(answer)
            return true
        }
    }

    /// One call after another, each over what the one before left.
    private func inTurn(_ act: @escaping @MainActor (PolkaOwnReading) async -> Bool) async -> Bool {
        let before = asked
        let turn = Task { [weak self] in
            _ = await before?.value
            guard let self else { return false }
            return await act(self)
        }
        asked = turn
        return await turn.value
    }

    private func call(_ name: PieceCore.Call, _ fields: [String: Any]) async -> String? {
        let (core, request) = (core, facadeRequest(KeyChoice.fields(fields, moved: player.sound.semitones)))
        let answer = await MusicCore.run { core.send(name, request) }
        if let words = FacadeAnswer.message(answer) {
            refused(words)
            return nil
        }
        return answer
    }

    private func take(_ answer: String) {
        guard let read = FacadeAnswer.decode(OwnReadingAnswer.self, answer, of: "ownReading") else { return }
        if read.sections != sections { sections = read.sections }
        if read.chords != chords { chords = read.chords }
    }

    private static func step(_ answer: String) -> Step? {
        guard let object = facadeObject(answer), let before = object["previous"] as? [String: Any], let after = object["state"] as? [String: Any] else { return nil }
        return Step(before: before, after: after)
    }
}
