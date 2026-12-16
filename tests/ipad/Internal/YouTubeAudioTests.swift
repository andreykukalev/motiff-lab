import XCTest
@testable import MotiffLab

/// «По ссылке YouTube», only in Andrei's own builds (src/ipad/App/project.internal.yml; these tests are in the build only
/// then): which links it takes and the file name a video's title gives. Nothing here reaches YouTube.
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

        guard case .failure(let refused) = await YouTubeAudio.piece("https://vimeo.com/123", language: "ru") else {
            return XCTFail("a link that is not YouTube made a piece")
        }
        XCTAssertEqual(refused, .sound(.notLink))
    }

    func testAVideosTitleGivesAFileNameFilesCanHold() {
        XCTAssertEqual(YouTubeAudio.fileName("Einaudi: Nuvole Bianche / live"), "Einaudi Nuvole Bianche live")
        XCTAssertEqual(YouTubeAudio.fileName("К Элизе — Бетховен"), "К Элизе — Бетховен")
        XCTAssertEqual(YouTubeAudio.fileName(" ...\n "), "YouTube")
        XCTAssertEqual(YouTubeAudio.fileName(String(repeating: "a", count: 300)).count, 100)
    }
}
