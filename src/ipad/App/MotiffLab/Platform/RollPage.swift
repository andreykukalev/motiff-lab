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
    case load, theme, position, passage, names, zoom, rhythm
}

/// A step of the lanes' scale (`fall-zoom.ts`, ZoomStep): fewer or more bars, fewer or more octaves in view, the keys an
/// octave lower or higher, the whole place, and the view as it opens.
enum RollZoomStep: String, CaseIterable, Sendable {
    case timeIn, timeOut, keysIn, keysOut, lower, higher, place, opening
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
        let notes: [String: Any] = ["ids": roll.ids, "notes": roll.notes, "bars": roll.bars]
        try await call(.load, ["roll": notes, "middleC": roll.middleC, "dark": dark] as [String: Any])
    }

    func theme(dark: Bool) async {
        await send(.theme, dark)
    }

    func position(_ place: RollPosition) async {
        await send(.position, ["tick": place.tick, "playing": place.playing, "at": place.at * 1000] as [String: Any])
    }

    /// The stretch that falls round and round, or none (nil).
    func passage(_ span: Range<Double>?) async {
        await send(.passage, span.map { ["start": $0.lowerBound, "end": $0.upperBound] as Any } ?? NSNull())
    }

    func names(_ anchors: [ReadingAnchorsAnswer.Anchor]) async {
        await send(.names, anchors.map { ["id": $0.noteId, "name": $0.name] })
    }

    func zoom(_ step: RollZoomStep) async {
        await send(.zoom, step.rawValue)
    }

    /// The rhythm of two hands as one strip in the lanes' place (`rhythm.hands`, with the strip's words), or the lanes
    /// again (nil).
    func rhythm(_ hands: RhythmHandsAnswer?, labels: [String: String]) async {
        await send(.rhythm, ["hands": hands.map { $0.argument as Any } ?? NSNull(), "labels": labels] as [String: Any])
    }
}

extension RollAnswer {
    /// How many numbers each note takes in `notes`.
    static let noteFields = 7
    /// The keys of an octave.
    static let octave = 12

    private static let middleCPitch = 60

    /// The middle C's name as the notes are named now, for its key.
    var middleC: String {
        names.rows.first.flatMap { $0.indices.contains(Self.middleCPitch) ? $0[Self.middleCPitch] : nil } ?? ""
    }

    /// A note that sounds: its name without the octave («до»), and its pitch.
    struct Sounding: Equatable {
        let name: String
        let pitch: Int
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
