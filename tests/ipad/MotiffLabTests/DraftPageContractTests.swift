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
        rows: [.init(variant: "v_0001", document: 0, staves: 2, lines: ["r0-bar-1"], onsets: [DraftOnset(tick: 0, note: "r0-n_0001")],
                     bars: [.init(number: 9, onset: 0, end: 720, meter: [3, 8], at: 0, atEnd: 720)],
                     differences: [.init(hand: "left", onset: 0, end: 720)], title: "Try 1", own: false, detail: "left hand in chords", written: false,
                     more: "Try 1: name, new try from it, back to what is written, delete",
                     size: "1 × 3/8", apart: false, why: "", stands: false, card: "Put into the piece: Try 1. 1 × 3/8, as in the piece", back: "",
                     spoken: "Try 1, left hand in chords, 1 bar, 3/8, as in the piece", play: "Play, Try 1", pause: "Pause, Try 1")],
        open: "Open in the notes", text: 1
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
        await page.bare(true)

        XCTAssertEqual(record.calls.map(\.script), DraftCommand.allCases.map { "return draft.\($0.rawValue)(argument)" }, "each function once")
        for (command, call) in zip(DraftCommand.allCases, record.calls) {
            XCTAssertEqual([call.argument] as NSArray, [arguments[command.rawValue]] as NSArray, "the argument of \(command)")
        }
        XCTAssertEqual(record.reported, [])
    }

    func testEveryExampleMessageDecodesAndAnotherIsReported() throws {
        let messages = try XCTUnwrap(Self.contract()["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.map { DraftEvent($0) }, [.play("v_0001"), .choose("v_0001"), .open, .paper,
                                                      .more(.init(variant: "v_0001", button: CGRect(x: 700, y: 230, width: 44, height: 44))),
                                                      .put("v_0001"), .takeOut("v_0001")])
        XCTAssertEqual(record.reported, [])
        XCTAssertNil(DraftEvent(["play": 1]))
        XCTAssertNil(DraftEvent(["gone": true]))
        XCTAssertNil(DraftEvent(["more": ["variant": "v_0001"]]))
        XCTAssertEqual(record.reported.count, 3)
    }
}
