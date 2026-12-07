import SwiftUI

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

    /// The one line under the switch: off, the notes as recognised; on, how many corrections, how many no longer fit and
    /// how many were laid on a near note.
    func stateLine(_ text: UIText) -> String {
        guard on else { return text["edits.off"] }
        var parts = [text.count("edits.count", count)]
        if !unfit.isEmpty { parts.append(text.count("edits.unfit", unfit.count)) }
        if !moved.isEmpty { parts.append(text.format("edits.moved", String(moved.count))) }
        return parts.joined(separator: " · ")
    }
}

/// «Мои правки» in «Вид», below `LayersList` (`ScoreBar`; More's until v1.12): a rule, the switch, its one line, and while
/// on, the notes whose corrections no longer fit, each with «Убрать»; nothing before the piece has corrections. The switch
/// waits while the roll's note editor holds a draft (music-core refuses it then).
struct EditsLayerSection: View {
    @ObservedObject var checkModel: CheckModel
    let text: UIText
    /// The notes listed at most; the others come up as these are taken out.
    static let listed = 4

    var body: some View {
        if let edits = checkModel.editsLayer, edits.shows {
            let editing = checkModel.noteEditor != nil
            VStack(alignment: .leading, spacing: CGFloat.ds("s-2")) {
                Rectangle().fill(Color.ds("hairline")).frame(height: 1)
                Toggle(text["edits.title"], isOn: Binding(get: { edits.on }, set: { checkModel.switchEdits(on: $0) }))
                    .dsType(.label)
                    .foregroundStyle(Color.ds("ink"))
                    .tint(Color.ds("accent"))
                    .disabled(editing)
                    .accessibilityHint(text["settings.editsLayerHint"])
                Text(editing ? text["padEdits.saveEditFirst"] : edits.stateLine(text))
                    .dsType(.caption)
                    .foregroundStyle(Color.ds("ink-2"))
                    .fixedSize(horizontal: false, vertical: true)
                let rows = edits.on ? edits.unfitNotes : []
                if !rows.isEmpty {
                    Text(text["edits.unfitHeading"]).overline().padding(.top, CGFloat.ds("s-1"))
                    ForEach(Array(rows.prefix(Self.listed))) { note in row(note, editing: editing) }
                    if rows.count > Self.listed {
                        Text(text.format("padEdits.more", String(rows.count - Self.listed)))
                            .dsType(.caption)
                            .foregroundStyle(Color.ds("ink-2"))
                    }
                }
            }
            .padding(.top, CGFloat.ds("s-2"))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(text["edits.title"])
        }
    }

    /// A note's corrections that no longer fit: amber, as the player's own marks, its bar and why, and «Убрать».
    private func row(_ note: EditsLayerState.UnfitNote, editing: Bool) -> some View {
        HStack(alignment: .center, spacing: CGFloat.ds("s-2")) {
            Circle()
                .fill(Color.ds("amber"))
                .frame(width: CGFloat.ds("s-2"), height: CGFloat.ds("s-2"))
                .accessibilityHidden(true)
            Text(text.format("padEdits.unfitRow", String(note.bar), note.reasons.joined(separator: ", ")))
                .dsType(.caption)
                .foregroundStyle(Color.ds("ink"))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: CGFloat.ds("s-2"))
            Button(text["edits.drop"]) { checkModel.dropUnfitEdits([note.id]) }
                .buttonStyle(DSButtonStyle(kind: .quiet, compact: true))
                .disabled(editing)
                .accessibilityHint(text["edits.dropHint"])
        }
        .accessibilityElement(children: .contain)
    }
}
