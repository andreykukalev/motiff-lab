import XCTest

@testable import MotiffLab

/// The contract of two places compared: `ComparePage` calls exactly the functions listed in tests/contracts/compare-page.json, each with the
/// example's argument, and `CompareEvent` decodes every example message: the file tests/shared/compare-page-contract.test.mjs checks
/// compare.js against. The file is read where it lies in the repository (`#filePath`).
@MainActor
final class ComparePageContractTests: XCTestCase {
    private final class Record {
        var reported: [String] = []
        var calls: [(script: String, argument: Any?)] = []
    }

    private let record = Record()

    override func setUp() async throws {
        let record = record
        CompareEvent.broken = { record.reported.append($0) }
    }

    override func tearDown() async throws {
        CompareEvent.broken = FacadeAnswer.loud
    }

    private static func contract() throws -> [String: Any] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("contracts/compare-page.json")
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any], url.path)
    }

    private static let places = CompareShown(
        notes: "<svg></svg>",
        compared: true,
        rows: [.init(number: "1", name: "theme", address: "0–4", spoken: "Phrase 1, theme, pickup to bar 4", play: "Listen: Phrase 1", pause: "Pause"),
               .init(number: "2", name: "", address: "4–8", spoken: "Phrase 2, bars 4–8", play: "Listen: Phrase 2", pause: "Pause")],
        bars: [.init(first: "0.", second: ""), .init(first: "1.", second: "5.")],
        differences: [.init(from: 1, to: 1, lines: ["E → D"], spoken: "Difference, bar 1, bar 5: E, in the second D. Play", notes: ["r0_n_0021", "r1_n_0048"])],
        folds: [.init(from: 2, to: 4, first: "2–4", second: "6–8", word: "the same", spoken: "bars 2–4 and bars 6–8: the same. Unfold")],
        text: 1.5
    )

    func testThePortCallsExactlyTheListedFunctionsWithTheirArguments() async throws {
        let contract = try Self.contract(), arguments = try XCTUnwrap(contract["arguments"] as? [String: Any])
        XCTAssertEqual(CompareCommand.allCases.map(\.rawValue), contract["commands"] as? [String])
        XCTAssertEqual(CompareEvent.Kind.allCases.map(\.rawValue), contract["events"] as? [String])
        let record = record
        let page = ComparePage { script, given in
            record.calls.append((script, given["argument"]))
            return nil
        }
        try await page.show(Self.places)
        await page.sound(CompareSounding(difference: 0))
        await page.bare(true)
        XCTAssertEqual(record.calls.map(\.script), CompareCommand.allCases.map { "return compare.\($0.rawValue)(argument)" }, "each function once")
        for (command, call) in zip(CompareCommand.allCases, record.calls) {
            XCTAssertEqual([call.argument] as NSArray, [arguments[command.rawValue]] as NSArray, "the argument of \(command)")
        }
    }

    func testEveryExampleMessageDecodesAndAnotherIsReported() throws {
        let messages = try XCTUnwrap(Self.contract()["messages"] as? [[String: Any]])
        XCTAssertEqual(messages.map { CompareEvent($0) }, [.play(1), .difference(0), .pause, .paper])
        XCTAssertEqual(record.reported, [])
        XCTAssertNil(CompareEvent(["play": "1"]))
        XCTAssertNil(CompareEvent(["gone": true]))
        XCTAssertEqual(record.reported.count, 2)
    }
}
