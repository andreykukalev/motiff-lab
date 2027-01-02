import XCTest

@testable import MotiffLab

/// The roll page's contract (decision record 0031, step 12; the v0.7 blueprint's B7): `RollPage` calls exactly the
/// functions listed in tests/contracts/roll-page.json, each with the example's argument, and
/// `RollEvent` decodes every example message: the file tests/shared/roll-page-contract.test.mjs checks roll.js against.
/// The file is read where it lies in the repository (`#filePath`).
@MainActor
final class RollPageContractTests: XCTestCase {
    /// What was told to `RollEvent.broken`, and the calls the port made, kept outside the main actor.
    private final class Record {
        var reported: [String] = []
        var calls: [(name: String, script: String, argument: Any?)] = []
    }

    private let record = Record()
    private var reported: [String] { record.reported }

    override func setUp() async throws {
        let record = record
        RollEvent.broken = { record.reported.append($0) }
    }

    override func tearDown() async throws {
        RollEvent.broken = FacadeAnswer.loud
    }

    private static func contract() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/roll-page.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], url.path)
    }

    /// A value as JSON text with sorted keys, so a sent argument compares with the file's.
    private static func json(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "null" }
        let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .fragmentsAllowed])
        return data.map { String(decoding: $0, as: UTF8.self) } ?? "unwritable"
    }

    func testTheAppNamesExactlyThePagesFunctionsAndMessages() throws {
        let contract = try Self.contract()
        XCTAssertEqual(RollCommand.allCases.map(\.rawValue).sorted(), try XCTUnwrap(contract["commands"] as? [String]).sorted())
        XCTAssertEqual(RollEvent.Kind.allCases.map(\.rawValue).sorted(), try XCTUnwrap(contract["events"] as? [String]).sorted())
    }

    /// Each typed method once, with the example's values: the calls are exactly the contract's functions, each with exactly
    /// the example's argument.
    func testThePortCallsExactlyTheListedFunctionsWithTheirArguments() async throws {
        let arguments = try XCTUnwrap(Self.contract()["arguments"] as? [String: Any])
        let record = record
        let page = RollPage { script, given in
            let name = String(script.dropFirst("return roll.".count).prefix { $0 != "(" })
            record.calls.append((name, script, given["argument"]))
            return nil
        }
        try await page.load(Self.roll, dark: false)
        await page.theme(dark: true)
        await page.position(RollPosition(tick: 960, playing: true, at: 125))
        await page.look(at: 1920)
        await page.passage(720..<2160, once: false, from: 1440)
        await page.names(shown: true)
        let was = DraftTryNotesAnswer.Changed.Was(pitch: 75, onset: 240, length: 240, name: "D♯")
        let edit = RollEdit(step: .sixteenths, selected: "n_0002", changed: [.init(id: "n_0002", element: "n_0002", removed: false, was: was), .init(id: "n_0009", element: "n_0009", removed: false, was: nil)],
                            written: "written") { _ in }
        await page.edit(edit, names: ["C", "C♯"])
        await page.zoom(.timeOut)
        let hands = RhythmHandsAnswer(
            bars: [.init(number: 1, onset: 0, end: 720)], beats: [.init(at: 0, number: 1), .init(at: 240, number: 2), .init(at: 480, number: 3)], right: [RhythmSpan(onset: 0, end: 240)],
            left: [RhythmSpan(onset: 0, end: 720)], together: [0], inferred: false
        )
        await page.rhythm(hands, words: RollRhythmWords(strip: "The rhythm of bar 1 in two lines", right: "right", left: "left"))

        XCTAssertEqual(record.calls.map(\.name).sorted(), RollCommand.allCases.map(\.rawValue).sorted(), "each function once")
        for call in record.calls {
            XCTAssertEqual(call.script, "return roll.\(call.name)(argument)")
            XCTAssertEqual(Self.json(call.argument), Self.json(arguments[call.name]), "the argument of \(call.name)")
        }
        XCTAssertEqual(reported, [])
    }

    /// The contract's two notes.
    private static var roll: RollAnswer {
        let keys = [String](repeating: "", count: 128)
        let names = RollAnswer.Names(notes: ["E5", "D♯5"], keyTicks: [0], rows: [keys], short: ["E", "D♯"], shortRows: [keys], octaves: [], voices: [])
        return RollAnswer(ids: ["n_0001", "n_0002"], notes: [0, 240, 76, 0, 0, 0, 1, 240, 240, 75, 0, 0, 0, 1], bars: [0, 720, 0, 1], end: 720, names: names)
    }

    func testTheStepsOfTheScaleAreThePages() throws {
        XCTAssertEqual(RollZoomStep.allCases.map(\.rawValue), try XCTUnwrap(Self.contract()["zoomSteps"] as? [String]))
    }

    func testEveryExampleMessageDecodesIntoItsKind() throws {
        let messages = try XCTUnwrap(Self.contract()["messages"] as? [[String: Any]])
        for message in messages {
            let events = RollEvent.events(in: message)
            XCTAssertEqual(events.count, 1, "\(message)")
            XCTAssertEqual(events.first.map(Self.kind)?.rawValue, message.keys.first, "\(message)")
        }
        XCTAssertEqual(Set(messages.flatMap(RollEvent.events(in:)).map(Self.kind)), Set(RollEvent.Kind.allCases))
        XCTAssertEqual(reported, [])
    }

    func testTheExampleMessagesCarryWhatTheAppReads() throws {
        let messages = try XCTUnwrap(Self.contract()["messages"] as? [[String: Any]])
        let events = messages.flatMap(RollEvent.events(in:))
        guard case let .zoom(zoom)? = events.first(where: { Self.kind($0) == .zoom }) else { return XCTFail("a scale") }
        XCTAssertEqual(zoom.bars, 3)
        XCTAssertEqual(RollZoomStep.allCases.filter { !zoom.can($0) }, [.timeOut, .higher])
        guard case let .drag(fields)? = events.first(where: { Self.kind($0) == .drag }) else { return XCTFail("a drag") }
        XCTAssertEqual(PlayheadGesture(message: fields), .move(2400), "the lanes led are Playback's to read")
        guard case let .seek(tick)? = events.first(where: { Self.kind($0) == .seek }) else { return XCTFail("a seek") }
        XCTAssertEqual(tick, 1920)
        guard case let .key(pitch, down)? = events.first(where: { Self.kind($0) == .key }) else { return XCTFail("a key") }
        XCTAssertEqual(pitch, 60)
        XCTAssertTrue(down)
        let asked = events.compactMap { event in if case .edit(let asked) = event { asked } else { nil } }
        XCTAssertEqual(asked, [.pick("n_0002"), .change(.init(id: "n_0002", pitch: 83, onset: 240, length: 240))])
    }

    func testWhatThePageNeverSendsIsReported() {
        XCTAssertEqual(RollEvent.events(in: ["drag": ["phase": "spin"]]).count, 1, "the phase is Playback's to read")
        XCTAssertEqual(reported, [])
        XCTAssertTrue(RollEvent.events(in: ["seek": 1920]).isEmpty)
        XCTAssertTrue(RollEvent.events(in: ["key": ["pitch": 60]]).isEmpty)
        XCTAssertTrue(RollEvent.events(in: ["somethingNew": true]).isEmpty)
        XCTAssertEqual(reported.count, 3, "\(reported)")
    }

    private static func kind(_ event: RollEvent) -> RollEvent.Kind {
        switch event {
        case .zoom: .zoom
        case .space: .space
        case .seek: .seek
        case .blank: .blank
        case .drag: .drag
        case .key: .key
        case .edit(.pick): .pick
        case .edit(.change): .change
        }
    }
}
