import Foundation

/// «Мои правки: вкл / выкл» as music-core answers it (version 0.5, contract 12; on the iPad since v0.6.5): the open
/// answer's "edits" and every corrections answer carry "count", and once the piece is open with a layer, "layer" ("on" or
/// "off"), "moved" and "unfit". A piece opened strictly (a new import, a recording heard) answers no "layer": all its
/// corrections fit and are laid, as with the layer on. The player's corrections are always kept: off only shows the
/// notes as recognised, and a correction that no longer fits stays in the piece until the player takes it out.
struct EditsLayerState: Equatable, Sendable {
    /// A correction laid on a near note of the same pitch, not on the one it names.
    struct Moved: Equatable, Sendable {
        var noteId: String
        var to: String
        var bar: Int
    }

    /// A correction that no longer fits the notes, with music-core's reason ("missing", "changed", "idTaken") and words.
    struct Unfit: Equatable, Sendable {
        var noteId: String
        var bar: Int
        var reason: String
        var text: String
    }

    /// One row of the list: the corrections of one note that no longer fit, taken out together (`corrections.drop`).
    struct UnfitNote: Identifiable, Equatable, Sendable {
        var id: String
        var bar: Int
        /// Why, in music-core's words, each once.
        var reasons: [String]
    }

    /// False while the corrections are off: the notes are as recognised and no correction can be made.
    var on = true
    /// How many corrections the piece's edit log holds, laid or not.
    var count = 0
    var moved: [Moved] = []
    var unfit: [Unfit] = []

    init(count: Int) {
        self.count = count
    }

    /// The layer of a corrections answer (`PieceCore.corrections`) or of the open answer's "edits" (`EditsLayerAnswer`):
    /// with no "layer", "moved" or "unfit" (a piece opened strictly), on with none.
    init(_ answer: EditsLayerAnswer) {
        count = answer.count
        on = answer.layer != "off"
        moved = (answer.moved ?? []).map { Moved(noteId: $0.noteId, to: $0.to, bar: $0.bar) }
        unfit = (answer.unfit ?? []).map { Unfit(noteId: $0.noteId, bar: $0.bar, reason: $0.reason, text: $0.text) }
    }

    /// The state a piece opened with, from the open answer's text: its "edits", else (opened strictly, or "edits" that
    /// cannot be read) every correction laid, as many as its project says it has.
    static func opened(_ answer: String) -> EditsLayerState {
        if let edits = FacadeAnswer.decode(OpenedEdits.self, answer, of: "open")?.edits { return EditsLayerState(edits) }
        return EditsLayerState(count: ((facadeObject(answer)?["project"] as? [String: Any])?["corrections"] as? NSNumber)?.intValue ?? 0)
    }

    /// `corrections.layer`: on lays the corrections one by one, off leaves them out; with the bar Check lists, if any.
    static func layerRequest(on: Bool, bar: Int?) -> [String: Any] {
        correctionsRequest(["on": on], bar: bar)
    }

    /// `corrections.drop`: the notes whose corrections no longer fit, taken out of the edit log.
    static func dropRequest(_ noteIds: [String], bar: Int?) -> [String: Any] {
        correctionsRequest(["noteIds": noteIds], bar: bar)
    }

    /// A corrections call's fields with the bar whose notes it answers with, when there is one; without it music-core
    /// answers for the piece's first bar, 0 for a pickup, rather than a bar 1 the app would guess and the piece may not have.
    static func correctionsRequest(_ fields: [String: Any], bar: Int?) -> [String: Any] {
        var request = fields
        if let bar { request["bar"] = bar }
        return request
    }

    /// Shown in «Вид» once the piece has corrections, or while they are off, so they can be turned on again.
    var shows: Bool { count > 0 || !on }

    /// The corrections that no longer fit, one row per note, in music-core's order.
    var unfitNotes: [UnfitNote] {
        var rows: [UnfitNote] = []
        for entry in unfit {
            if let index = rows.firstIndex(where: { $0.id == entry.noteId }) {
                if !rows[index].reasons.contains(entry.text) { rows[index].reasons.append(entry.text) }
            } else {
                rows.append(UnfitNote(id: entry.noteId, bar: entry.bar, reasons: [entry.text]))
            }
        }
        return rows
    }
}
