import XCTest
@testable import MotiffLab

/// What a PDF's reading left in doubt (canvas PD-18): the pages not read by their places, what the page draws of them with a
/// PDF to open and without, their words for VoiceOver, what a touch opens, and the strip's marks at the ends.
@MainActor
final class ScoreDoubtsTests: XCTestCase {
    private let bars = [CheckShelf.DoubtfulBar(bar: 5, span: 3840..<4800)]
    private let pages = [UnreadPage(page: 2, bar: 9, tick: 7680, after: false), UnreadPage(page: 3, bar: 9, tick: 7680, after: false),
                         UnreadPage(page: 6, bar: 12, tick: 10560, after: true)]

    /// The arguments of each `checks` the page was sent.
    private func sheet() -> (page: RecordingScorePage, sent: () -> [[String: Any]]) {
        let page = RecordingScorePage()
        var sent: [[String: Any]] = []
        page.called = { command, argument in
            if command == .checks, let argument = argument as? [String: Any] { sent.append(argument) }
        }
        return (page, { sent })
    }

    func testPagesNotReadOneAfterAnotherHaveOnePlace() {
        let places = ScoreDoubts.Unread.placed(pages)
        XCTAssertEqual(places.map(\.pages), [[2, 3], [6]])
        XCTAssertEqual(places.map(\.after), [false, true])
        XCTAssertEqual(ScoreDoubts.Unread.placed([]), [])
    }

    func testWithNoPdfTheDoubtsShowAndOpenNothing() async throws {
        let doubts = ScoreDoubts(), text = UIText.current
        let (page, sent) = sheet()
        await doubts.show(bars, pages, on: page)
        XCTAssertEqual(sent().count, 1)
        let bar = try XCTUnwrap((sent()[0]["doubtful"] as? [[String: Any]])?.first)
        XCTAssertEqual(bar["tick"] as? Double, 3840)
        XCTAssertEqual(bar["bar"] as? Int, 5)
        XCTAssertNil(bar["label"], "a number that is no button")
        let place = try XCTUnwrap((sent()[0]["unread"] as? [[String: Any]])?.first)
        XCTAssertEqual(place["page"] as? Int, 2, "the first of the two")
        XCTAssertEqual(place["text"] as? String, text["polkaPdf.doubt.silent.alone"])
        XCTAssertNil(place["open"])
        XCTAssertNil(place["picture"])
        XCTAssertNil(doubts.page(ofBar: 5))
        doubts.took(.checkFlag(5))
    }

    func testThePdfIsOpenedAtABarInDoubtAndAtAPageNotRead() async throws {
        let doubts = ScoreDoubts(), text = UIText.current
        let (page, sent) = sheet()
        await doubts.show(bars, pages, on: page)
        var opened: [Int] = [], drawn: [[Int]] = []
        doubts.reach(ScoreDoubts.Pdf(page: { Int($0 / 1920) + 1 }, open: { opened.append($0) }, pictures: { pages in
            drawn.append(pages)
            return pages.contains(2) ? [2: "data:2"] : [:]
        }))
        for _ in 0..<200 where sent().count < 3 { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(sent().count, 3, "at once, then with the pictures")
        XCTAssertEqual(drawn.first, [2, 6], "of one reading of the PDF")
        let places = try XCTUnwrap(sent().last?["unread"] as? [[String: Any]])
        XCTAssertEqual(places.map { $0["picture"] as? String }, ["data:2", nil])
        XCTAssertEqual(places.map { $0["open"] as? String }, [text["polkaPdf.doubt.open"], text["polkaPdf.doubt.open"]])
        XCTAssertNotNil((sent().last?["doubtful"] as? [[String: Any]])?.first?["label"])
        doubts.took(.checkFlag(5))
        doubts.took(.unreadPage(6))
        doubts.took(.checkFlag(7))
        XCTAssertEqual(opened, [3, 6], "nothing for a bar with no doubt")
        XCTAssertEqual(doubts.page(ofBar: 9), 2)
    }

    func testABarSaysWhatIsInDoubtAtIt() async {
        let doubts = ScoreDoubts(), text = UIText.current
        await doubts.show(bars, pages, on: RecordingScorePage())
        XCTAssertEqual(doubts.words("bar 5", bar: 5), text.format("polkaPdf.doubt.bar", "bar 5"))
        XCTAssertEqual(doubts.words("bar 9", bar: 9), text.format("polkaPdf.doubt.before", "bar 9", UnreadPage.words([2, 3], text)))
        XCTAssertEqual(doubts.words("bar 12", bar: 12), text.format("polkaPdf.doubt.after", "bar 12", UnreadPage.words([6], text)))
        XCTAssertEqual(doubts.words("bar 6", bar: 6), "bar 6")
        let russian = UIText(language: "ru")
        XCTAssertEqual(UnreadPage.words([2], russian), "страница 2 не прочитана")
        XCTAssertEqual(UnreadPage.words([2, 5], russian), "страницы 2 и 5 не прочитаны")
        XCTAssertEqual(UnreadPage.words([2, 5, 6], russian), "3 страницы не прочитаны")
    }

    func testAMarkOnTheStripStandsWholeAtItsEnds() {
        XCTAssertEqual(PolkaStripDoubts.within(0, half: 11, 600), 11)
        XCTAssertEqual(PolkaStripDoubts.within(600, half: 11, 600), 589)
        XCTAssertEqual(PolkaStripDoubts.within(300, half: 11, 600), 300)
    }
}
