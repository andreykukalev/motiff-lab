import Foundation
import WebKit

// The roll's web page (`Web/roll.js` over `Scripts/roll`) as the app sees it, through one port (decision record 0031,
// step 12; the v0.7 blueprint's B7), as `ScorePage` is the score's: the functions the page offers (`window.roll`) and the
// messages it posts (`RollEvent.swift`). The lists and an example of each are the contract, kept in
// `tests/contracts/roll-page.json` and checked against `roll.js` by `tests/shared/roll-page-contract.test.mjs` and
// against this file by `RollPageContractTests`, so a function, an argument's field or a message renamed on one side fails
// both suites, not the lanes on the iPad.

/// The functions of `window.roll`; the only place that names them.
enum RollCommand: String, CaseIterable {
    case load, theme, position, look, passage, names, edit, zoom, rhythm
}

/// A step of the lanes' scale (`fall-zoom.ts`, ZoomStep): a bar fewer or more in view, an octave fewer or more, the keys
/// an octave lower or higher.
enum RollZoomStep: String, CaseIterable, Sendable {
    case timeIn, timeOut, keysIn, keysOut, lower, higher
}

/// Where the player is: its tick, whether it plays, and when it was there, in seconds of CACurrentMediaTime.
struct RollPosition: Equatable, Sendable {
    var tick: Double
    var playing: Bool
    var at: Double
}

/// Calls the roll page's functions, one typed method each: the one place that builds the roll's JavaScript. A call whose
/// failure does not matter (the page draws what it was sent, or it is not loaded yet) swallows it; only `load` throws.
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

    private func call(_ command: RollCommand, _ argument: Any) async throws {
        let (script, arguments) = pageScript("roll", command.rawValue, argument)
        _ = try await run(script, arguments)
    }

    private func send(_ command: RollCommand, _ argument: Any) async {
        try? await call(command, argument)
    }

    /// Shows a piece's notes (music-core's `roll` answer).
    func load(_ roll: RollAnswer, dark: Bool) async throws {
        let notes: [String: Any] = ["ids": roll.ids, "notes": roll.notes, "bars": roll.bars, "names": ["short": roll.names.short]]
        try await call(.load, ["roll": notes, "dark": dark] as [String: Any])
    }

    func theme(dark: Bool) async {
        await send(.theme, dark)
    }

    func position(_ place: RollPosition) async {
        await send(.position, ["tick": place.tick, "playing": place.playing, "at": place.at * 1000] as [String: Any])
    }

    /// The tick the lanes stand at while the cursor is scrolled out of sight; nil: at the cursor.
    func look(at tick: Double?) async {
        await send(.look, tick ?? NSNull())
    }

    /// The stretch that falls, round and round or `once`, and where the place in it begins (`from`), later than the stretch
    /// where the bar before it sounds too; or none (nil).
    func passage(_ span: Range<Double>?, once: Bool, from: Double? = nil) async {
        let argument = span.map { span -> Any in
            ["start": span.lowerBound, "end": span.upperBound, "once": once, "from": from ?? span.lowerBound] as [String: Any]
        }
        await send(.passage, argument ?? NSNull())
    }

    /// Whether the notes' names are written on the lanes.
    func names(shown: Bool) async {
        await send(.names, shown)
    }

    /// The notes are changed by hand, the keys named `names` by their pitch; nil: they are only played.
    func edit(_ edit: RollEdit?, names: [String]) async {
        await send(.edit, edit?.argument(names: names) ?? NSNull())
    }

    func zoom(_ step: RollZoomStep) async {
        await send(.zoom, step.rawValue)
    }

    /// The rhythm of two hands as one strip in the lanes' place (`rhythm.hands`) with its words, or the lanes again (nil).
    func rhythm(_ hands: RhythmHandsAnswer?, words: RollRhythmWords) async {
        let said = ["strip": words.strip, "right": words.right, "left": words.left]
        await send(.rhythm, ["hands": hands.map { $0.argument as Any } ?? NSNull(), "words": said] as [String: Any])
    }
}

/// The words of the two hands' rhythm: what VoiceOver says of it, and the hands' names before their lines.
struct RollRhythmWords: Equatable {
    var strip = ""
    var right = ""
    var left = ""
}

extension RollAnswer {
    /// How many numbers each note takes in `notes`.
    static let noteFields = 7
    /// Where a note's hand stands among its numbers, and what tells the left and the right.
    static let handField = 5, leftHand = 1, rightHand = 2
    /// The keys of an octave.
    static let octave = 12

    /// A note that sounds: its name without the octave («до»), and its pitch.
    struct Sounding: Equatable {
        let name: String
        let pitch: Int
    }

    /// The notes of one hand alone, or of both; a note of no known hand is only both's.
    func of(_ hand: PlayerHands) -> RollAnswer {
        guard hand != .both else { return self }
        let wanted = hand == .left ? Self.leftHand : Self.rightHand
        let kept = ids.indices.filter { index in
            let at = index * Self.noteFields + Self.handField
            return notes.indices.contains(at) && notes[at] == wanted
        }
        func pick(_ all: [String]) -> [String] { all.count == ids.count ? kept.map { all[$0] } : all }
        let fields = kept.flatMap { notes[($0 * Self.noteFields)..<(($0 + 1) * Self.noteFields)] }
        let names = Names(notes: pick(names.notes), keyTicks: names.keyTicks, rows: names.rows, short: pick(names.short),
                          shortRows: names.shortRows, octaves: names.octaves, voices: names.voices)
        return RollAnswer(ids: pick(ids), notes: fields, bars: bars, end: end, names: names)
    }

    /// The notes that sound at a tick, the lowest first, each pitch once.
    func sounding(at tick: Double) -> [Sounding] {
        var found: [Int: Sounding] = [:]
        for index in ids.indices {
            let at = index * Self.noteFields
            guard at + Self.noteFields <= notes.count, names.short.indices.contains(index) else { break }
            let onset = Double(notes[at])
            if onset <= tick, tick < onset + Double(notes[at + 1]) {
                found[notes[at + 2]] = Sounding(name: names.short[index], pitch: notes[at + 2])
            }
        }
        return found.values.sorted { $0.pitch < $1.pitch }
    }
}
