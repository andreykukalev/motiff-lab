import WebKit

// The roll's web page (`Web/roll.js` over `Scripts/roll`) as the app sees it, through one port (decision record 0031,
// step 12; the v0.7 blueprint's B7), as `ScorePage` is the score's: the functions the page offers (`window.roll`), what
// they answer, and the messages it posts (`RollEvent.swift`). The lists and an example of each are the contract, kept in
// `tests/contracts/roll-page.json` and checked against `roll.js` by `tests/shared/roll-page-contract.test.mjs` and
// against this file by `RollPageContractTests`, so a function, an argument's field (at any depth roll.js reads it) or a
// message renamed on one side fails both suites, not the roll on the iPad. What roll.js passes on whole to piano-roll.ts
// unread (the labels, the frame, the tuplets, the arrays of music-core's payload) is checked there by key no further.

/// The functions of `window.roll`; the only place that names them.
enum RollCommand: String, CaseIterable {
    case load, nextColour, colour, theme, position, selection, noteNames, highlight, edit, lanes, input, shape
    case zoom, frame, passage, tuplets, rhythm
}

/// Calls the roll page's functions, one typed method each: the one place that builds the roll's JavaScript and reads
/// what a function answers. A call whose failure does not matter (the page draws what it was sent, or it is not loaded
/// yet) swallows it, as the roll always has; only `load` throws.
@MainActor
final class RollPage {
    /// Runs a function's body in the page and answers what it returns.
    typealias Run = @MainActor (_ script: String, _ arguments: [String: Any]) async throws -> Any?

    private let run: Run

    init(run: @escaping Run) {
        self.run = run
    }

    /// The page in the roll's web view, in the page's world.
    convenience init(_ webView: WKWebView) {
        self.init { script, arguments in
            try await webView.callAsyncJavaScript(script, arguments: arguments, contentWorld: .page)
        }
    }

    private func call(_ command: RollCommand, _ argument: Any? = nil) async throws -> Any? {
        let (script, arguments) = pageScript("roll", command.rawValue, argument)
        return try await run(script, arguments)
    }

    private func send(_ command: RollCommand, _ argument: Any) async {
        _ = try? await call(command, argument)
    }

    /// Shows a piece (`roll`, music-core's answer passed on with every field it writes) and answers the colouring shown and
    /// whether another one tells the notes apart; `frame` the zoom and view to start from, nil for none.
    func load(roll: RollAnswer, labels: [String: String], noteNames: Bool, dark: Bool, colourBy: String, keep: Bool, frame: [String: Double]?) async throws -> RollShown {
        let data: [String: Any] = [
            "roll": roll.argument, "labels": labels, "noteNames": noteNames, "dark": dark, "colourBy": colourBy, "keep": keep, "frame": frame.map { $0 as Any } ?? NSNull(),
        ]
        return RollShown(try await call(.load, data))
    }

    /// The next colouring that tells the notes apart; nil when the page did not answer.
    func nextColour() async -> String? {
        let answer = try? await call(.nextColour)
        return colouring(answer, of: .nextColour)
    }

    /// The colouring chosen in Settings, when the piece allows it; answers the colouring shown, nil when the page did not answer.
    func colour(_ by: String) async -> String? {
        let answer = try? await call(.colour, by)
        return colouring(answer, of: .colour)
    }

    private func colouring(_ answer: Any?, of command: RollCommand) -> String? {
        guard let answer else { return nil }
        guard let by = answer as? String else {
            RollEvent.broken("the roll page's \(command.rawValue) answered no colouring")
            return nil
        }
        return by
    }

    /// The roll's zoom and view now, for the "Notes" view; nil before the roll first drew, or for a value that is no number.
    func frame() async -> [String: Double]? {
        let answer = try? await call(.frame)
        guard let object = answer as? [String: Any] else { return nil }
        var frame: [String: Double] = [:]
        for key in ["zoom", "rowScale", "scroll", "pitchTop"] {
            guard let value = (object[key] as? NSNumber)?.doubleValue, value.isFinite else { return nil }
            frame[key] = value
        }
        return frame
    }

    func theme(dark: Bool) async {
        await send(.theme, dark)
    }

    /// Where the player is; with the lanes also the place as bar.beat and whether the selection loops.
    func position(_ tick: Double, playing: Bool, label: String, looping: Bool) async {
        await send(.position, ["tick": tick, "playing": playing, "label": label, "looping": looping] as [String: Any])
    }

    func selection(_ shown: RollShownSelection) async {
        await send(.selection, shown.argument)
    }

    func noteNames(_ on: Bool) async {
        await send(.noteNames, on)
    }

    /// The places of a fact lit on the roll; none clears them.
    func highlight(_ places: [RollLitPlace]) async {
        await send(.highlight, ["places": places.map { ["onset": $0.onset, "end": $0.end, "noteIds": $0.noteIds] as [String: Any] }])
    }

    func edit(_ editor: RollEditorShown) async {
        await send(.edit, editor.argument)
    }

    func lanes(_ on: Bool) async {
        await send(.lanes, on)
    }

    /// Who edits and who moves the roll: RollInput.page with RollPlaceInput's fields, as they build it.
    func input(_ fields: [String: Any]) async {
        await send(.input, fields)
    }

    /// How Select picks notes: "box" or "lasso".
    func shape(_ by: String) async {
        await send(.shape, by)
    }

    /// A step of the zoom: `axis` "time", "pitch", "fit" or "overview"; `direction` +1 in, −1 out.
    func zoom(_ axis: String, _ direction: Int) async {
        await send(.zoom, ["axis": axis, "direction": direction] as [String: Any])
    }

    /// Binds the roll to the passage Expand shows, or lets it go (nil).
    func passage(_ span: Range<Double>?) async {
        await send(.passage, span.map { ["start": $0.lowerBound, "end": $0.upperBound] as Any } ?? NSNull())
    }

    /// The tuplet groups as blocks ({start, end} in ticks).
    func tuplets(_ spans: [[String: Double]]) async {
        await send(.tuplets, spans)
    }

    /// The rhythm of two hands as one strip in the roll's place (`rhythm.hands`, with the strip's words), or the roll
    /// again (nil).
    func rhythm(_ hands: RhythmHandsAnswer?, labels: [String: String]) async {
        await send(.rhythm, ["hands": hands.map { $0.argument as Any } ?? NSNull(), "labels": labels] as [String: Any])
    }
}

extension RollAnswer {
    /// How many numbers each note takes in `notes`.
    static let noteFields = 7

    /// The answer without the notes `hidden` (closed notes, v1.18): their ids, numbers and names left out, every other
    /// field as music-core wrote it; the answer itself when none is hidden.
    func without(_ hidden: Set<String>) -> RollAnswer {
        let kept = ids.indices.filter { !hidden.contains(ids[$0]) }
        guard kept.count < ids.count else { return self }
        let fields = Self.noteFields
        let each = { (names: [String]) in kept.compactMap { names.indices.contains($0) ? names[$0] : nil } }
        let spelled = Names(
            notes: each(names.notes), keyTicks: names.keyTicks, rows: names.rows, short: each(names.short), shortRows: names.shortRows,
            octaves: names.octaves, voices: names.voices
        )
        return RollAnswer(
            ids: kept.map { ids[$0] }, notes: kept.flatMap { notes.dropFirst($0 * fields).prefix(fields) }, bars: bars, end: end, names: spelled
        )
    }

    /// The answer as `load` passes it to the page: music-core's fields with their names, as `roll-model.ts` reads them.
    var argument: [String: Any] {
        let spelled: [String: Any] = [
            "notes": names.notes, "keyTicks": names.keyTicks, "rows": names.rows, "short": names.short, "shortRows": names.shortRows,
            "octaves": names.octaves, "voices": names.voices.map { ["track": $0.track, "voice": $0.voice, "name": $0.name] as [String: Any] },
        ]
        return ["ids": ids, "notes": notes, "bars": bars, "end": end, "names": spelled]
    }
}

/// What `load` answers: the colouring shown ("hand" when it says none) and whether the piece allows another.
struct RollShown: Equatable {
    var colourBy: String
    var canChangeColour: Bool

    init(_ answer: Any?) {
        let shown = answer as? [String: Any]
        if shown == nil { RollEvent.broken("the roll page's load answered no object") }
        colourBy = shown?["colourBy"] as? String ?? "hand"
        canChangeColour = ((shown?["modes"] as? [Any])?.count ?? 0) > 1
    }
}

/// What `selection` shows: the selection's span shaded with its notes lit (and ringed when it was chosen by notes,
/// `picked`), or none; and the span that loops, or none.
struct RollShownSelection: Equatable {
    struct Selected: Equatable {
        var start: Double
        var end: Double
        var ids: [String]
        var picked: [String]?
    }

    var selected: Selected?
    var loop: Range<Double>?

    var argument: [String: Any] {
        var data: [String: Any] = [:]
        if let selected {
            var fields: [String: Any] = ["start": selected.start, "end": selected.end, "ids": selected.ids]
            if let picked = selected.picked { fields["picked"] = picked }
            data["selected"] = fields
        }
        if let loop {
            data["loop"] = ["start": loop.lowerBound, "end": loop.upperBound]
        }
        return data
    }
}

/// A place of a fact lit on the roll (`highlight`): its onset, end and notes.
struct RollLitPlace: Equatable {
    var onset: Double
    var end: Double
    var noteIds: [String]
}

/// What `edit` shows: the note editor on or off, its tool, and the note picked (sent only while it is on).
struct RollEditorShown: Equatable {
    var on = false
    var tool = "move"
    var picked: String?

    var argument: [String: Any] {
        var data: [String: Any] = ["on": on, "tool": tool]
        if on, let picked { data["picked"] = picked }
        return data
    }
}

/// The note editor on the roll while it is open (testing item 15; `CheckModel.noteEditor`): the tool a press uses ("move",
/// "add" or "delete"), what Undo, Reset and Save can do, and the note the arrows and Delete act on.
struct NoteEditorState: Equatable, Sendable {
    var tool = "move"
    var canUndo = false
    var changed = false
    var canReset = false
    var picked: String?
}
