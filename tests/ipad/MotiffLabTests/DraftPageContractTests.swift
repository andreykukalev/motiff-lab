import XCTest

@testable import MotiffLab

/// The contract of the draft's page: `DraftPage` calls exactly the functions listed in tests/contracts/draft-page.json, each with the example's
/// argument, and `DraftEvent` decodes every example message: the file tests/shared/draft-page-contract.test.mjs checks
/// draft.js against. The file is read where it lies in the repository (`#filePath`).
@MainActor
final class DraftPageContractTests: XCTestCase {
    /// What was told to `DraftEvent.broken`, and the calls the port made, kept outside the main actor.
    private final class Record {
        var reported: [String] = []
        var calls: [(script: String, argument: Any?)] = []
    }

    private let record = Record()

    override func setUp() async throws {
        let record = record
        DraftEvent.broken = { record.reported.append($0) }
    }

    override func tearDown() async throws {
        DraftEvent.broken = FacadeAnswer.loud
    }

    private static func contract() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/draft-page.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], url.path)
    }

    /// The contract's sheet.
    private static let sheet = DraftSheetShown(
        notes: ["<svg></svg>"],
        rows: [.init(variant: "v_0001", document: 0, lines: ["r0-bar-1"], onsets: [DraftOnset(tick: 0, note: "r0-n_0001")],
                     bars: [.init(number: 9, onset: 0, end: 720, meter: [3, 8], at: 0, atEnd: 720)],
                     edited: ["r0-n_0001"], differences: [.init(hand: "left", onset: 0, end: 720)], title: "Try 1", own: false, detail: "left hand in chords", written: false,
                     more: "Try 1: name, new try from it, back to what is written, delete",
                     size: "1 × 3/8", apart: false, why: "", stands: false, card: "Put into the piece: Try 1. 1 × 3/8, as in the piece", back: "",
                     spoken: "Try 1, left hand in chords, 1 bar, 3/8, as in the piece", play: "Play, Try 1", pause: "Pause, Try 1",
                     offer: false, asked: "", heard: false, chords: [.init(sign: "Am", silent: false, spoken: "The chord of bar 9: Am. Change")])],
        beside: .init(title: "Recording", detail: "0:00–0:19", spoken: "Recording, 0:00–0:19", play: "Play the recording", pause: "Pause the recording", notes: false,
                      views: .init(name: "The recording beside: sound or notes", sound: "Sound", notes: "Notes of the recording"), pro: "Pro", open: "Open the recording",
                      pick: "", wave: [0.5, 0.25], shown: .init(from: 0, to: 24000), stretch: .init(from: 0, to: 19000),
                      edges: .init(from: "The beginning of the stretch", to: "The end of the stretch", earlier: "Earlier", later: "Later")),
        open: "Open in the notes", editing: "", text: 1
    )

    func testTheAppNamesExactlyThePagesFunctionsAndMessages() throws {
        let contract = try Self.contract()
        XCTAssertEqual(DraftCommand.allCases.map(\.rawValue).sorted(), try XCTUnwrap(contract["commands"] as? [String]).sorted())
        XCTAssertEqual(DraftEvent.Kind.allCases.map(\.rawValue).sorted(), try XCTUnwrap(contract["events"] as? [String]).sorted())
    }

    func testThePortCallsExactlyTheListedFunctionsWithTheirArguments() async throws {
        let arguments = try XCTUnwrap(Self.contract()["arguments"] as? [String: Any])
        let record = record
        let page = DraftPage { script, given in
            record.calls.append((script, given["argument"]))
            return nil
        }
        try await page.show(Self.sheet)
        await page.choose("v_0002", beside: "v_0001")
        await page.position(RollPosition(tick: 960, playing: true, at: 125))
        await page.passage(end: 1440, once: false, turns: [DraftTurn(variant: "v_0001", onset: 0, end: 720, at: 0), DraftTurn(variant: "v_0002", onset: 0, end: 720, at: 720)],
                           now: RollPosition(tick: 960, playing: true, at: 125))
        await page.listen(RollPosition(tick: 1500, playing: true, at: 125))
        await page.bare(true)
        _ = await page.bars()

        XCTAssertEqual(record.calls.map(\.script), DraftCommand.allCases.map { "return draft.\($0.rawValue)(\($0 == .bars ? "" : "argument"))" }, "each function once")
        for (command, call) in zip(DraftCommand.allCases, record.calls) {
            XCTAssertEqual([call.argument ?? NSNull()] as NSArray, [try XCTUnwrap(arguments[command.rawValue])] as NSArray, "the argument of \(command)")
        }
        XCTAssertEqual(record.reported, [])
    }

    func testTheBarsAnsweredAreReadWithTheirPlace() async throws {
        let answers = try XCTUnwrap(Self.contract()["answers"] as? [String: Any])
        let bars = await DraftPage { _, _ in answers["bars"] }.bars()
        XCTAssertEqual(bars.compactMap(PolkaPieceBarFrame.init), [PolkaPieceBarFrame(tick: 0, line: 0, frame: CGRect(x: 60, y: 120, width: 150, height: 120))])
        let none = await DraftPage { _, _ in nil }.bars()
        XCTAssertTrue(none.isEmpty, "a page that shows nothing")
    }

    func testEveryExampleMessageDecodesAndAnotherIsReported() throws {
        let messages = try XCTUnwrap(Self.contract()["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.map { DraftEvent($0) }, [.play("v_0001"), .pause, .choose("v_0001"), .open, .paper,
                                                      .more(.init(variant: "v_0001", button: CGRect(x: 700, y: 230, width: 44, height: 44))),
                                                      .put("v_0001"), .takeOut("v_0001"),
                                                      .chord(.init(variant: "v_0001", bar: 0, button: CGRect(x: 166, y: 322, width: 90, height: 44))),
                                                      .beside(.play), .stretch(from: 0, to: 19000)])
        XCTAssertEqual(record.reported, [])
        XCTAssertNil(DraftEvent(["play": 1]))
        XCTAssertNil(DraftEvent(["gone": true]))
        XCTAssertNil(DraftEvent(["more": ["variant": "v_0001"]]))
        XCTAssertNil(DraftEvent(["beside": "gone"]))
        XCTAssertNil(DraftEvent(["stretch": ["from": 0]]))
        XCTAssertEqual(record.reported.count, 5)
    }
}
