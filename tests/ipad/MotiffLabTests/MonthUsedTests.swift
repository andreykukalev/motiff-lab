import XCTest
@testable import MotiffLab

/// What the scan server says where a month of Pro has too little left (402 `limit`, 0053), and how the musician is told.
@MainActor
final class MonthUsedTests: XCTestCase {
    private let text = UIText.of("ru")

    private func words(_ answer: String) -> String? { MonthUsed(Data(answer.utf8))?.words(text) }

    func testPagesAndMinutesAreToldApartWithWhatIsLeft() {
        XCTAssertEqual(words(#"{"code": "limit", "counter": "pages", "left": 0}"#), "Страницы сканов и фото на этот месяц закончились.")
        XCTAssertEqual(words(#"{"code": "limit", "counter": "pages", "left": 3}"#), "Страниц сканов и фото в этом месяце осталось 3, здесь их больше.")
        XCTAssertEqual(words(#"{"code": "limit", "counter": "recordingSeconds", "left": 59}"#), "Минуты записей на этот месяц закончились.")
        XCTAssertEqual(words(#"{"code": "limit", "counter": "recordingSeconds", "left": 190}"#), "Минут записей в этом месяце осталось 3, здесь нужно больше.")
    }

    func testTheDayThereIsMoreIsSaidWithPartsOfASecondOrWithout() {
        for moment in ["2027-02-01T00:00:00Z", "2027-02-01T00:00:00.0000000+00:00"] {
            let used = MonthUsed(Data(#"{"code": "limit", "counter": "pages", "left": 0, "renews": "\#(moment)"}"#.utf8))
            XCTAssertEqual(used?.renews, Date(timeIntervalSince1970: 1_801_440_000), moment)
        }
    }

    /// A lack of Pro and a busy server are not a month used up.
    func testOnlyTheLimitIsAMonthUsed() {
        XCTAssertNil(words(#"{"code": "pro"}"#))
        XCTAssertNil(words("no json"))
        let limit = Data(#"{"code": "limit", "counter": "pages", "left": 0}"#.utf8)
        guard case .monthUsed = ScanServer.problem(402, limit, hosted: true, engine: nil) else { return XCTFail("the month") }
        XCTAssertEqual(ScanServer.problem(403, limit, hosted: true, engine: nil), .needsPro)
    }
}
