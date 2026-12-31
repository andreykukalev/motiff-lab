import XCTest

@testable import MotiffLab

/// What is written compared with a try on the draft's sheet (canvas DR-04, DR-06; instruction of 29.12, part 3, «Сравнить»): which pair, how it
/// takes turns, and where the sound goes on, from what music-core answers on the example piece (drafts.tries.json).
@MainActor
final class PolkaDraftCompareTests: XCTestCase {
    private typealias Asked = PolkaDraftChoice.Asked
    private let text = UIText(language: "en")

    private func answer<Answer: Decodable>(_ index: Int, _ call: String) throws -> Answer {
        try XCTUnwrap(FacadeAnswer.decode(Answer.self, FacadeAnswerFixturesTests.answers("drafts.tries")[index].text, of: call))
    }

    /// What is written, a try in its bars and one twice as long.
    private func rows() throws -> [PolkaDraftRow] { PolkaDraftRow.rows(of: try answer(4, "drafts.lanes"), text) }

    func testAPairIsAlwaysWhatIsWrittenAndOneTry() throws {
        let rows = try rows()
        var choice = PolkaDraftChoice()
        choice.choose(rows[0].variant, in: rows)
        choice.compare(in: rows)
        XCTAssertEqual(choice.asks(of: rows), Asked(row: rows[2], beside: rows[0]), "nothing compared yet and no try chosen: the last one, whole")

        choice.choose(rows[1].variant, in: rows)
        XCTAssertEqual(choice.asks(of: rows), Asked(row: rows[1], beside: rows[0]), "another try takes its place in the pair")

        choice.choose(rows[0].variant, in: rows)
        XCTAssertFalse(choice.comparing, "what is written is heard alone")
        choice.compare(in: rows)
        XCTAssertEqual(choice.row, rows[1].variant, "the last pair is back")

        choice.stop()
        XCTAssertEqual(choice.asks(of: rows), Asked(row: rows[1]), "the try stays chosen")
        choice.choose(rows[2].variant, in: rows)
        choice.compare(in: rows)
        XCTAssertEqual(choice.row, rows[1].variant, "the last pair, whatever row was chosen since")
        XCTAssertEqual(choice.partner(in: [rows[0], rows[2]])?.variant, rows[2].variant, "with that try deleted, another")
    }

    func testBarByBarIsOnlyOverTheSameBarsAndIsKeptForThem() throws {
        let rows = try rows()
        XCTAssertEqual(rows.map(\.sameBars), [false, true, false])
        var choice = PolkaDraftChoice()
        choice.compare(with: rows[1].variant, turns: .bars, in: rows)
        XCTAssertEqual(choice.asks(of: rows)?.turns, .bars)
        choice.choose(rows[2].variant, in: rows)
        XCTAssertEqual(choice.asks(of: rows)?.turns, .whole)
        XCTAssertFalse(PolkaDraftChoice.can(.bars, with: rows[2]))
        choice.choose(rows[1].variant, in: rows)
        XCTAssertEqual(choice.asks(of: rows)?.turns, .bars)
    }

    /// The one try as written: nothing to compare. A try deleted from the pair gives way to another.
    func testWithNoTryLeftThereIsNoComparison() throws {
        let rows = try rows(), plain = PolkaDraftRow.rows(of: try answer(1, "drafts.lanes"), text)
        var choice = PolkaDraftChoice()
        choice.compare(in: plain)
        XCTAssertFalse(choice.comparing)
        var heard = plain[0]
        heard.heard = true
        choice.compare(in: plain + [heard])
        XCTAssertFalse(choice.comparing, "the notes of the recording beside are nothing to compare the one try with")

        choice.compare(with: rows[2].variant, in: rows)
        let left = Array(rows.prefix(2))
        XCTAssertNil(choice.asks(of: left))
        choice.choose(rows[1].variant, in: left)
        XCTAssertTrue(choice.comparing)
        choice.choose(plain[0].variant, in: plain)
        XCTAssertFalse(choice.comparing)
        XCTAssertEqual(choice.asks(of: plain), Asked(row: plain[0]))
    }

    /// The turns music-core answers, and the same moment of the same row as the comparison begins and ends.
    func testTheSoundGoesOnAtTheSameMomentOfTheSameRow() throws {
        let rows = try rows(), told: DraftVariantAnswer = try answer(7, "drafts.open")
        XCTAssertEqual(told.turns?.count, 8, "four bars of each")
        let bars = PolkaDraftHeard(Asked(row: rows[1], beside: rows[0], turns: .bars), turns: told.turns)
        XCTAssertEqual(bars.end, 2 * rows[0].end)
        XCTAssertEqual([0, 720, 1_440, 2_200].map { bars.turn(at: $0)?.variant }, [rows[0], rows[1], rows[0], rows[1]].map(\.variant))

        let alone = PolkaDraftHeard(Asked(row: rows[1]), turns: nil), written = PolkaDraftHeard(Asked(row: rows[0]), turns: nil)
        XCTAssertEqual(bars.after(alone, at: 900).from, 2_340, "the second bar's turn of the try")
        XCTAssertEqual(bars.after(written, at: 900).from, 1_620, "and of what is written")
        XCTAssertEqual(alone.after(bars, at: 1_620).from, 900, "its turn or not, the place is the same")
        XCTAssertEqual(PolkaDraftHeard(Asked(row: rows[2]), turns: nil).after(bars, at: 1_620).from, 0, "a pace of its own has no such place")
        XCTAssertEqual(bars.after(nil, at: 300).from, 0)

        var slow = rows[2]
        slow.changed.toggle()
        XCTAssertEqual(PolkaDraftHeard(Asked(row: slow), turns: nil).after(PolkaDraftHeard(Asked(row: rows[2]), turns: nil), at: 900).from, 900, "a note of it changed, it plays on")
    }
}
