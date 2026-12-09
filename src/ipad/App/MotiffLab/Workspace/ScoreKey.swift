import SwiftUI

/// «Другая тональность» on the score (version 1.10, spec «Другая тональность», ADR 0027 section 10): the key the piece's
/// notes show and sound in, chosen in «Тональность» on the bottom shelf (`KeyButton`, v1.13; in «Инструмент» until then;
/// `KeyChoice`, kept on this iPad for the piece) and what music-core says of it (notation's "key"). The one owner of the choice: every call that shows or plays the Notes takes
/// `shown` from here (the pages, the guitar version, the focus card; the player and the roll as the screen tells them).
/// Offered on the piece's own notes only (a project id to keep it by); a draft's view and notes shown over the piece keep
/// their own key, so they show as written. The piece never changes: «Сохранить в этой тональности» makes a draft of it.
@MainActor
final class KeyViewModel: ObservableObject {
    /// The piece's choice, as the player made it.
    @Published private(set) var choice = KeyChoice()
    /// notation's "key" for the key shown, as last read (`read`); nil before, where not offered, and for a piece music-core
    /// writes no notation for.
    @Published private(set) var answer: NotationKeyAnswer.Answer?
    /// The circle of fifths with its short labels («C», «a», «F♯»), as the Reference draws it (`reference.key` on piece 0
    /// with no key chosen): the row's circle is drawn on it. Read once, with the first answer.
    @Published private(set) var circle: KeyCircle?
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
        if circle == nil, read?.circle.isEmpty == false {
            let body = facadeRequest(["language": UIText.current.language, "naming": DeviceSettings.shared["notes.naming"]])
            circle = ReferenceAnswer(answer: await MusicCore.run { PieceCore.sendWithoutPiece(.referenceKey, body) })?.circle
        }
        guard asked == shown else { return }
        answer = read
    }

    /// Insights' line while the notes are moved (decision 3 of the 1.10 plan): the facts describe the piece as written,
    /// named by its key once read; nil as written.
    func factsNote(_ text: UIText) -> String? {
        guard moved else { return nil }
        return answer?.original.map { text.format("key.factsOriginal", $0.name) } ?? text["key.factsOriginalNoKey"]
    }

    /// The name of the key shown, once read for it; nil before, and where the piece states no key.
    var shownName: String? {
        guard let answer, answer.semitones == shown else { return nil }
        return answer.shown?.name
    }

    /// The name of the written key, once read (the same for every key shown); nil before, and where the piece states none.
    var originalName: String? { answer?.original?.name }

    /// What the shelf's «Тональность» says (v1.13, `KeyButton`), in its `form`.
    func words(_ text: UIText, _ form: KeyWords = .shelf) -> String {
        KeyWords.say(original: originalName, shown: shownName, semitones: shown, text, form)
    }

    /// The widest words the shelf's key can say for this piece in `form`, held hidden under them (E-key-18): as written,
    /// each key of the circle music-core gave, and the octave's move; so a key chosen in its popover never changes the
    /// shelf's size under it.
    func widest(_ text: UIText, _ form: KeyWords) -> [String] {
        let say = { (name: String?, semitones: Int) in KeyWords.say(original: self.originalName, shown: name, semitones: semitones, text, form) }
        let names: [String?] = [nil] + (answer?.circle.map { Optional($0.name) } ?? [])
        let said = [say(originalName, 0)] + names.flatMap { name in [-KeyChoice.farthest, KeyChoice.farthest].map { say(name, $0) } }
        return said.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
    }

    /// What VoiceOver hears of the shelf's key: «Тональность: ля минор»; moved «Тональность: си минор, перенесена на +2.
    /// Как написано: ля минор», or «Тональность перенесена на +3» where the piece states no key.
    func spoken(_ text: UIText) -> String {
        guard let badge = KeyChoice.badge(shown) else { return words(text, .menu) }
        guard let original = originalName else { return text.format("key.movedNoKeyLabel", badge) }
        return text.format("key.movedLabel", shownName ?? badge, badge, original)
    }
}

/// The shelf's key in words (v1.13 plan item 1): on the shelf, short where it has little room, and as an item of its «⋯».
enum KeyWords {
    /// «Тональность: ля минор»; moved «ля минор → си минор».
    case shelf
    /// The key shown alone: «ля минор», moved «си минор» (E-key-18: the shelf short of room; the icon says it is the key).
    case short
    /// An item of the shelf's «⋯», named whole: «Тональность: ля минор», moved «Тональность: ля минор → си минор».
    case menu

    /// The words for the written key `original` and the key shown, by their names once read, moved `semitones`. As written:
    /// the name, or «Тональность» before it is read and where the piece states no key. Moved: the move («+3») stands for the
    /// key shown while it is read, where the piece states no key, and at an octave, whose name is the written one's.
    static func say(original: String?, shown: String?, semitones: Int, _ text: UIText, _ form: KeyWords) -> String {
        guard let badge = KeyChoice.badge(semitones) else {
            guard let shown else { return text["key.title"] }
            return form == .short ? shown : text.format("key.shelf", shown)
        }
        let target = shown.flatMap { $0 == original ? nil : $0 } ?? badge
        guard form != .short, let original else { return form == .short ? target : text.format("key.shelf", target) }
        let moved = text.format("key.moved", original, target)
        return form == .menu ? text.format("key.shelf", moved) : moved
    }
}

/// ScoreController's part of «Другая тональность»: the key chosen and laid out, and the one rule for notes that are not the
/// written ones.
extension ScoreController {
    /// The player's key in «Тональность» (`KeyViewModel.choose`, the shelf's `KeyButton`): the notes laid out again in it,
    /// landing on the page in view as a new guitar choice does; what music-core names it read again. The player and the
    /// roll follow it through the screen (`ScoreWorkspace.notesSound`, `RollController.semitones`), so what plays or loops
    /// carries on in the new key.
    func chooseKey(_ semitones: Int) {
        // The roll's note editor writes the pitches it shows: open, the key waits for its Save or Cancel (E-key-7).
        if checkModel.noteEditor != nil {
            showNotice("key.whileEditing")
            return
        }
        guard keyModel.choose(semitones) else { return }
        notesShownChanged()
        Task {
            await readKey()
            // Expand's card, open, shows its bars in the new key too, and the version in focus sounds in it.
            await focusModel.engraveCard()
            await focusModel.updateVersion()
        }
    }

    /// What music-core names the key shown, read again for the piece on the page.
    func readKey() async {
        guard let piece else { return }
        await keyModel.read(on: piece.id)
    }

    /// Why the Pen is off on the notes shown, when they are not the written ones (v1.10, one rule for both views): a guitar
    /// version's notes (`guitar.noPen`) or the piece in another key (`key.noPen`); nil on the written notes. The player's
    /// ink lies over the written notes, so there it is hidden, not deleted (`sendInkHiddenNow`).
    var penRefusal: String? {
        if guitar.shown != nil { return "guitar.noPen" }
        return keyModel.moved ? "key.noPen" : nil
    }

    /// The Pen asked for on notes that are not the written ones (`penRefusal`): refused, with the word why.
    func penRefused(_ on: Bool) -> Bool {
        guard on, let why = penRefusal else { return false }
        penModel.penOn = false
        showNotice(why)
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

/// The workspace's part: the player and the roll follow the key shown, and «Сохранить в этой тональности».
extension ScoreWorkspace {
    /// The key shown changed (`KeyViewModel.shown`): the player sounds the notes moved from the same place, what loops
    /// looping on (`Player.semitones`), the roll shows and names them moved (`RollController.semitones`), and «Как читать
    /// эти знаки» reads the signs drawn in it and the harmony's returns name its chords (`InsightsController.rereadInKeyShown`);
    /// the notes keep their ids, so the selection stays.
    func keyShown(_ semitones: Int) {
        closedNotes.end() // another view of the notes (brief, lane `closed`): what was closed opens
        player.semitones = semitones
        roll.semitones = semitones
        Task { [weak self] in await self?.insights.rereadInKeyShown() }
        // A way tried in Insights sounds on in the new key, from where it is, as the piece's notes do.
        Task { [weak self] in
            guard let notes = await self?.insights.trialHeardAgain() else { return }
            self?.player.setVariation(notes)
        }
    }

    /// «Сохранить в этой тональности»: a draft of the whole piece in the key shown (`drafts.newInKey`), opened, its toast's
    /// «Отменить» taking it away again; why not, on the score's problem line.
    func saveInKey(show: (ScoreScreenContent.ShownView) -> Void) async {
        let semitones = score.keyModel.shown
        guard semitones != 0 else { return }
        guard let draft = await sources.saveInKey(semitones) else {
            // A tap not sent while another step runs says nothing (`refused`).
            if sources.refused(false) { score.showProblem(sources.status) }
            return
        }
        await showDraft(draft, show: show)
    }
}

/// The screen's part: «Сохранить в этой тональности» where it is tapped.
extension ScoreScreenContent {
    /// «Сохранить в этой тональности» (v1.10, free): the draft in the key shown, opened over the piece.
    func saveInKey() {
        Task { await workspace.saveInKey { switchShown(to: $0) } }
    }
}
