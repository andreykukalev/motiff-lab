import XCTest

@testable import MotiffLab

/// The playback model of version 0.5.2 (#495 UX-10, PlaybackModel) on the case file the web's reference runs too
/// (Golden/playback-model.json, tests/shared/playback-model.test.mjs on Scripts/playback/playback-model.ts): the steps to the
/// engine, the state after them and what the views draw, case by case; and bar.beat.
final class PlaybackPositionTests: XCTestCase {
    private final class Marker {}

    private struct Malformed: Error {
        let what: String
    }

    func testThePortAnswersEveryCaseAsTheReferenceDoes() throws {
        // The iPad's own rules (v0.6.3, #608 item 3; 0.8, answers 14 and 16; 17.12, the one cursor): its cases stand in for the
        // shared ones they name, or add the score's `place` and how the place changed; the web runs the shared ones.
        let own = try Self.file("playback-model-ipad")
        let replaces = try XCTUnwrap(own["replaces"] as? [String])
        let ownCases = try XCTUnwrap(own["cases"] as? [[String: Any]])
        let replaced = Set(replaces)
        let shared = try Self.cases()
        XCTAssertEqual(Set(shared.compactMap { $0["name"] as? String }).intersection(replaced), replaced, "each case replaced is in the shared file")
        let cases = shared.filter { !replaced.contains($0["name"] as? String ?? "") } + ownCases
        XCTAssertGreaterThan(cases.count, 40, "the case file is read whole")
        let rules = Set(cases.compactMap { $0["rule"] as? String })
        for rule in ["view", "T1", "T2", "T3", "T4", "T5", "T6", "T7", "T8", "T9", "T10", "T11", "T12", "T13", "T14", "T15", "T16"] {
            XCTAssertTrue(rules.contains(rule), "a case for \(rule)")
        }
        for one in cases {
            let label = "\(one["rule"] as? String ?? "?"): \(one["name"] as? String ?? "?")"
            var state = try Self.state(one["given"], label)
            if one["event"] != nil {
                let event = try Self.event(one["event"], label)
                let steps = try Self.steps(one["steps"], label)
                let then = try Self.state(one["then"], label)
                let decided = PlaybackModel.next(state, event)
                XCTAssertEqual(decided.steps, steps, "\(label): the steps to the engine")
                XCTAssertEqual(decided.state, then, "\(label): the state once the engine has them")
                state = decided.state
            }
            if one["view"] != nil {
                let view = try Self.view(one["view"], label)
                XCTAssertEqual(PlaybackModel.view(of: state), view, "\(label): what the views draw")
            }
        }
    }

    /// The score and the roll report a playhead's handle as `{ drag: { phase, handle, tick } }` (#495 UX-08).
    func testAPlayheadGestureIsReadFromThePagesMessage() {
        XCTAssertEqual(PlayheadGesture(message: ["phase": "grab", "handle": "blue"] as [String: Any]), .grab(.blue))
        XCTAssertEqual(PlayheadGesture(message: ["phase": "move", "handle": "black", "tick": 960] as [String: Any]), .move(960))
        XCTAssertEqual(PlayheadGesture(message: ["phase": "place", "handle": "black", "tick": 3840] as [String: Any]), .place(3840), "a long press puts it down (#582 item 12)")
        XCTAssertEqual(PlayheadGesture(message: ["phase": "release", "handle": "black", "tick": NSNull()] as [String: Any]), .release)
        XCTAssertNil(PlayheadGesture(message: ["phase": "grab", "handle": "green"] as [String: Any]), "no such playhead")
        XCTAssertNil(PlayheadGesture(message: ["phase": "move", "handle": "black"] as [String: Any]), "a move without its tick")
        XCTAssertNil(PlayheadGesture(message: nil))
    }

    func testTheEngineLoopsTheSelectionOnlyWhileCycleIsOn() {
        let selection = 960.0..<1920.0
        XCTAssertEqual(PlaybackModel.engineLoop(.init(selection: selection, loop: true, tick: 0, transport: .stopped)), selection)
        XCTAssertNil(PlaybackModel.engineLoop(.init(selection: selection, loop: false, tick: 0, transport: .stopped)))
        XCTAssertNil(PlaybackModel.engineLoop(.init(selection: nil, loop: true, tick: 0, transport: .playing)))
    }

    /// The iPad's own (30.12): with `once` the selection holds the sound though Цикл is off, and the steps say so.
    func testASelectionPlayedOnceHoldsTheSound() {
        let selection = 960.0..<1920.0
        func state(at tick: Double, _ transport: TransportState = .stopped, loop: Bool = false, leadIn: Bool = false) -> PlaybackModel.State {
            .init(selection: selection, loop: loop, tick: tick, transport: transport, leadIn: leadIn, once: true)
        }
        XCTAssertNil(PlaybackModel.engineLoop(state(at: 960)), "it does not go round")
        XCTAssertEqual(PlaybackModel.next(state(at: 960), .press).steps, [.play])
        XCTAssertEqual(PlaybackModel.next(state(at: 0), .press).steps, [.seek(960), .play], "from outside, from its start")
        XCTAssertEqual(PlaybackModel.next(state(at: 0, leadIn: true), .press).steps, [.loopOff, .play, .once(selection)], "from before it, into it")
        XCTAssertEqual(PlaybackModel.next(state(at: 960, .playing, loop: true), .cycle).steps, [.once(selection)], "Цикл off")
        XCTAssertEqual(PlaybackModel.next(state(at: 0), .select(nil)).steps.first, .loopOff)
    }

    /// The window opened, or Цикл turned off in it, with the cursor outside the place: Play goes on from the cursor.
    func testTheCursorOutsideASelectionToSoundOnceIsKept() {
        let selection = 960.0..<1920.0
        for tick in [0.0, 2400.0] {
            let open = PlaybackModel.next(.init(selection: selection, loop: false, tick: tick, transport: .stopped), .once(true))
            XCTAssertEqual(open.steps, [.once(selection)])
            XCTAssertEqual(PlaybackModel.next(open.state, .press).steps, [.loopOff, .play, .once(selection)])
            let off = PlaybackModel.next(.init(selection: selection, loop: true, tick: tick, transport: .stopped, leadIn: true, once: true), .cycle)
            XCTAssertTrue(off.state.leadIn)
            let closed = PlaybackModel.next(off.state, .once(false))
            XCTAssertEqual(closed.steps, [.loopOff])
            XCTAssertFalse(closed.state.leadIn)
        }
        XCTAssertEqual(PlaybackModel.next(.init(selection: nil, loop: true, tick: 0, transport: .stopped), .once(true)).steps, [])
    }

    // MARK: - Reading the case file

    private static func cases() throws -> [[String: Any]] {
        try XCTUnwrap(file("playback-model")["cases"] as? [[String: Any]])
    }

    private static func file(_ name: String) throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle(for: Marker.self).url(forResource: name, withExtension: "json"), "\(name).json is bundled with the tests")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    }

    private static func number(_ value: Any?) -> Double? {
        (value as? NSNumber)?.doubleValue
    }

    private static func transport(_ value: Any?) -> TransportState? {
        (value as? String).flatMap(TransportState.init(rawValue:))
    }

    /// A selection [start, end), or nil for JSON's null.
    private static func span(_ value: Any?, _ label: String) throws -> Range<Double>? {
        guard let value, !(value is NSNull) else { return nil }
        guard let object = value as? [String: Any], let start = number(object["start"]), let end = number(object["end"]), start < end else {
            throw Malformed(what: "\(label): a selection")
        }
        return start..<end
    }

    private static func state(_ value: Any?, _ label: String) throws -> PlaybackModel.State {
        guard let object = value as? [String: Any], let loop = object["loop"] as? Bool, let tick = number(object["tick"]),
              let transport = transport(object["transport"]) else {
            throw Malformed(what: "\(label): a state")
        }
        let selection = try span(object["selection"], label)
        // The iPad's lead-in (answers 14 and 16): only its own cases write it; the shared file has none.
        let leadIn = object["leadIn"] as? Bool ?? false
        return PlaybackModel.State(selection: selection, loop: loop, tick: tick, transport: transport, leadIn: leadIn)
    }

    private static func event(_ value: Any?, _ label: String) throws -> PlaybackModel.Event {
        let object = value as? [String: Any] ?? [:]
        switch object["type"] as? String {
        case "press":
            return .press
        case "cycle":
            return .cycle
        case "report":
            if let tick = number(object["tick"]), let transport = transport(object["transport"]) {
                return .report(tick: tick, transport: transport)
            }
        case "select":
            let selection = try span(object["selection"], label)
            return .select(selection, try change(object, label))
        case "seek":
            if let at = number(object["at"]) { return .seek(at) }
        case "place":
            if let at = number(object["at"]) { return .place(at) }
        case "seekInLoop":
            if let at = number(object["at"]) { return .seekInLoop(at) }
        case "grab", "drag", "release":
            if let gesture = gesture(object) { return gesture }
        default:
            break
        }
        throw Malformed(what: "\(label): an event")
    }

    /// How the musician changed the place (the iPad's cases of 17.12): `new`, `edge`, or `back` with the cursor's `at`;
    /// none for a change no step of theirs made (`kept`).
    private static func change(_ object: [String: Any], _ label: String) throws -> PlaybackModel.PlaceChange {
        switch object["change"] as? String {
        case nil:
            return .kept
        case "new":
            return .new
        case "edge":
            return .edge
        case "back":
            if let at = number(object["at"]) { return .back(at) }
        default:
            break
        }
        throw Malformed(what: "\(label): a change of the place")
    }

    /// A playhead taken, dragged or let go (T14–T16); nil when a field is missing.
    private static func gesture(_ object: [String: Any]) -> PlaybackModel.Event? {
        let handle = (object["handle"] as? String).flatMap(PlaybackModel.Handle.init(rawValue:))
        switch object["type"] as? String {
        case "grab":
            return .grab
        case "drag":
            guard let handle, let at = number(object["at"]) else { return nil }
            return .drag(handle, to: at, jump: object["jump"] as? Bool ?? false)
        default:
            guard let handle, let resume = object["resume"] as? Bool else { return nil }
            return .release(handle, resume: resume)
        }
    }

    private static func steps(_ value: Any?, _ label: String) throws -> [TransportStep] {
        guard let list = value as? [[String: Any]] else { throw Malformed(what: "\(label): the steps") }
        return try list.map { step -> TransportStep in
            switch step["type"] as? String {
            case "pause":
                return .pause
            case "play":
                return .play
            case "loopOff":
                return .loopOff
            case "scrubEnd":
                return .scrubEnd
            case "scrub":
                if let from = number(step["from"]), let to = number(step["to"]) { return .scrub(from: from, to: to) }
            case "seek":
                if let at = number(step["at"]) { return .seek(at) }
            case "loop":
                if let start = number(step["start"]), let end = number(step["end"]), start < end { return .loop(start..<end) }
            default:
                break
            }
            throw Malformed(what: "\(label): a step")
        }
    }

    private static func view(_ value: Any?, _ label: String) throws -> PlaybackModel.View {
        guard let object = value as? [String: Any], let inside = object["inside"] as? Bool, let black = number(object["black"]),
              let playing = object["playing"] as? Bool, let at = number(object["at"]),
              let context = (object["context"] as? String).flatMap(PlaybackModel.Context.init(rawValue:)) else {
            throw Malformed(what: "\(label): a view")
        }
        return PlaybackModel.View(inside: inside, black: black, blue: number(object["blue"]), playing: playing, context: context, at: at)
    }

    func testBarBeatIsTheBeatThePositionLiesInWrittenBarDotBeat() {
        let beats = BarBeats.read([
            .init(at: 0, downbeat: false, bar: 0, beat: 3),
            .init(at: 240, downbeat: true, bar: 1, beat: 1),
            .init(at: 480, downbeat: false, bar: 1, beat: 2),
            .init(at: 720, downbeat: false, bar: 1, beat: 3),
            .init(at: 960, downbeat: true, bar: 2, beat: 1),
        ], bars: [], end: 1680)
        XCTAssertEqual(beats.at(0)?.text, "0.3", "the pickup's beat as a selection counts it")
        XCTAssertEqual(beats.at(500)?.text, "1.2")
        XCTAssertEqual(beats.at(960)?.text, "2.1")
        XCTAssertEqual(beats.at(-5)?.text, "0.3")
        XCTAssertEqual(beats.address(of: 240..<960)?.text, "1.")
        XCTAssertEqual(beats.address(of: 240..<720)?.text, "1.1–1.2", "the last beat that starts inside")
        XCTAssertNil(BarBeats().at(100))
        XCTAssertTrue(BarBeats.read([.init(at: 0, downbeat: true, bar: nil, beat: nil)], bars: [], end: 480).marks.isEmpty, "an older answer without bar and beat")
    }

    func testThePageIsToldTheSelectionOnBothHands() {
        // 1.7.1: a selection is both hands, what sounds on every staff of the system.
        let shown = PlayheadsShown.selection(960..<1920)
        XCTAssertEqual(shown["start"] as? Double, 960)
        XCTAssertEqual(shown["end"] as? Double, 1920)
        XCTAssertNil(shown["hand"])
    }

    func testThePageIsToldTheBarBeforeThePlaceOnlyWhileItSounds() {
        // 17.12, C-04: «Такт до места» on, what sounds starts a bar before the place; the page draws that bar hatched.
        XCTAssertEqual(PlayheadsShown.lead(sounds: 1440..<3360, placeStart: 1920), 1440..<1920)
        XCTAssertNil(PlayheadsShown.lead(sounds: 1920..<3360, placeStart: 1920), "off: what sounds is the place")
        XCTAssertNil(PlayheadsShown.lead(sounds: nil, placeStart: 1920), "nothing held: nothing sounds before it")
        XCTAssertNil(PlayheadsShown.lead(sounds: 1440..<3360, placeStart: nil), "no place, no bar before it")
    }
}
