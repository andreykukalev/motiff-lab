import Combine
import Foundation

/// «Другая тональность» on the score (version 1.10, spec «Другая тональность», ADR 0027 section 10): the key the piece's
/// notes show and sound in (`KeyChoice`, kept on this iPad for the piece) and what music-core says of it (notation's
/// "key"). The one owner of the choice: every call that shows or plays the Notes takes `shown` from here. Offered on the
/// piece's own notes only (a project id to keep it by); notes shown over the piece keep their own key, so they show as
/// written. The piece never changes: a draft keeps another key.
@MainActor
final class KeyViewModel: ObservableObject {
    /// The piece's choice, as the player made it.
    @Published private(set) var choice = KeyChoice()
    /// notation's "key" for the key shown, as last read (`read`); nil before, where not offered, and for a piece music-core
    /// writes no notation for.
    @Published private(set) var answer: NotationKeyAnswer.Answer?
    /// The piece's project id, by which the choice is kept; nil where the key is not offered.
    private var project: String?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// Whether «Тональность» is offered: on the piece's own notes.
    var offered: Bool { project != nil }
    /// How many semitones from the written notes the Notes show and sound: the choice where it is offered, else 0.
    var shown: Int { project == nil ? 0 : choice.semitones }
    /// Whether the Notes show in another key than written.
    var moved: Bool { shown != 0 }

    /// Another piece: its choice as this iPad kept it, by `id` (its project id); none, as written and not offered (a draft's
    /// view, notes shown over the piece).
    func open(_ id: String?) {
        project = id
        choice = id.map { KeyChoice.saved($0, in: defaults) } ?? KeyChoice()
        answer = nil
    }

    /// The player's key, `semitones` from the written notes (an octave at most either way), kept for the piece at once;
    /// false when it is the one shown or not offered.
    @discardableResult
    func choose(_ semitones: Int) -> Bool {
        let next = KeyChoice().stepped(by: semitones)
        guard let project, next != choice else { return false }
        choice = next
        next.keep(project, in: defaults)
        return true
    }

    /// Reads what music-core says of the key shown (`notation`'s "key") for `piece`; an answer for a key chosen meanwhile is
    /// left for the newer one.
    func read(on piece: Int32) async {
        guard offered else { return }
        let asked = shown
        let read = await PieceCore(piece: piece).notationKey(asked).value?.key
        guard asked == shown else { return }
        answer = read
    }

    /// The name of the key shown, once read for it; nil before, and where the piece states no key.
    var shownName: String? {
        guard let answer, answer.semitones == shown else { return nil }
        return answer.shown?.name
    }

    /// The name of the written key, once read (the same for every key shown); nil before, and where the piece states none.
    var originalName: String? { answer?.original?.name }
}

/// ScoreController's part of «Другая тональность»: the key read, and the one rule for notes that are not the written ones.
extension ScoreController {
    /// What music-core names the key shown, read again for the piece on the page.
    func readKey() async {
        guard let piece else { return }
        await keyModel.read(on: piece.id)
    }

    /// Why the Pen is off on the notes shown, when they are not the written ones: the piece in another key (`key.noPen`);
    /// nil on the written notes. The player's ink lies over the written notes, so there it is hidden, not deleted
    /// (`sendInkHiddenNow`).
    var penRefusal: String? { keyModel.moved ? "key.noPen" : nil }

    /// The Pen asked for on notes that are not the written ones (`penRefusal`): refused, the Pen left off.
    func penRefused(_ on: Bool) -> Bool {
        guard on, penRefusal != nil else { return false }
        penModel.penOn = false
        return true
    }

    /// Why the roll's notes cannot be edited now (`CheckScore`): in another key the roll shows the notes moved, and an
    /// edit would write a moved pitch into the written notes.
    var noteEditRefusal: String? { keyModel.moved ? "key.noEdit" : nil }

    /// The semitones Expand's card shows its bars moved by (`FocusScore`), as the pages are.
    var semitonesShown: Int { keyModel.shown }

    /// The page told after a render whether the player's ink shows: not on notes that are not the written ones.
    func sendInkHiddenNow() async {
        await scorePage.send(.inkHidden, ["on": penRefusal != nil])
    }
}
