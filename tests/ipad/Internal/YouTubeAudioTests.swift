import XCTest
@testable import MotiffLab

/// «По ссылке YouTube» in Add piece, only in Andrei's own builds (src/ipad/App/project.internal.yml; these tests are in the
/// build only then): which links it takes, the file name a video's title gives, and its words in both languages. Nothing
/// here reaches YouTube.
@MainActor
final class YouTubeAudioTests: XCTestCase {
    func testItTakesALinkToAVideoAsTypedOrPasted() {
        XCTAssertNotNil(YouTubeAudio.videoLink("https://www.youtube.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertNotNil(YouTubeAudio.videoLink("  https://youtu.be/dQw4w9WgXcQ?si=abc \n"))
        XCTAssertNotNil(YouTubeAudio.videoLink("m.youtube.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertNotNil(YouTubeAudio.videoLink("https://music.youtube.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertEqual(YouTubeAudio.videoLink("youtu.be/dQw4w9WgXcQ")?.absoluteString, "https://youtu.be/dQw4w9WgXcQ")
    }

    func testItRefusesWhatIsNotYouTube() async {
        XCTAssertNil(YouTubeAudio.videoLink(""))
        XCTAssertNil(YouTubeAudio.videoLink("Für Elise"))
        XCTAssertNil(YouTubeAudio.videoLink("https://vimeo.com/123"))
        XCTAssertNil(YouTubeAudio.videoLink("https://notyoutube.com/watch?v=dQw4w9WgXcQ"))

        let text = UIText(language: "ru")
        guard case .failure(let refused) = await YouTubeAudio.piece("https://vimeo.com/123", text: text) else {
            return XCTFail("a link that is not YouTube made a piece")
        }
        XCTAssertEqual(refused.message, text["youtube.notLink"])
    }

    func testAVideosTitleGivesAFileNameFilesCanHold() {
        XCTAssertEqual(YouTubeAudio.fileName("Einaudi: Nuvole Bianche / live"), "Einaudi Nuvole Bianche live")
        XCTAssertEqual(YouTubeAudio.fileName("К Элизе — Бетховен"), "К Элизе — Бетховен")
        XCTAssertEqual(YouTubeAudio.fileName(" ...\n "), "YouTube")
        XCTAssertEqual(YouTubeAudio.fileName(String(repeating: "a", count: 300)).count, 100)
    }

    func testTheWayInHasItsWordsInBothLanguages() {
        for language in ["en", "ru"] {
            let text = UIText(language: language)
            let keys = ["youtube.title", "youtube.line", "youtube.detail", "youtube.prompt", "youtube.add", "youtube.notLink", "youtube.noSound", "youtube.failed"]
            for key in keys {
                XCTAssertNotEqual(text[key], key, "\(language): \(key)")
            }
        }
        XCTAssertEqual(AddPieceWay.youtube.title(UIText(language: "ru")), "По ссылке YouTube")
        XCTAssertTrue(AddPieceWay.allCases.contains(.youtube))
    }
}
