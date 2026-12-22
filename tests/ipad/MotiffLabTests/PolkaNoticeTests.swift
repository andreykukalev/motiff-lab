import XCTest
@testable import MotiffLab

/// The notices of a piece screen, the notes' or the recording's (kit rules, «Весь холст в виде «Лист на пюпитре»»,
/// 21.12): two to four words with what explains them in the (i), and a notice stays while its (i) is read.
@MainActor
final class PolkaNoticeTests: XCTestCase {
    /// E-pupitr-rest-1: the wait of the kit's time stops while the notice's (i) is open and starts anew when it is
    /// closed; the (i) of a notice that is gone changes nothing.
    func testANoticeStaysWhileItsInfoIsReadThenGoesAfterTheKitsTime() {
        let wait = PolkaNoticeWait()
        XCTAssertFalse(wait.runs, "no notice")
        let notice = PolkaSessionNotice(text: "Звук занят", detail: "Идёт звонок.")
        wait.begin(notice) {}
        // With VoiceOver or Switch Control a notice stays until it is closed, so nothing waits.
        let timed = PolkaNotice.shownFor != nil
        XCTAssertEqual(wait.runs, timed)
        wait.setRead(true, of: notice.id)
        XCTAssertFalse(wait.runs, "the (i) is open: the notice stays")
        wait.setRead(false, of: UUID())
        XCTAssertFalse(wait.runs, "another notice's (i)")
        wait.setRead(false, of: notice.id)
        XCTAssertEqual(wait.runs, timed, "closed: the kit's time from its beginning")
        let next = PolkaSessionNotice(text: "Место снято")
        wait.begin(next) {}
        wait.setRead(true, of: notice.id)
        XCTAssertEqual(wait.runs, timed, "the notice before no longer holds the wait")
    }

    /// Brief 7.1 rule 19 (what is missing, and the way to give it right there): the shelf's arrows with no own
    /// phrases say «Своих фраз нет» and offer «Поставить границу», no dead end; it is no place's way back.
    func testTheNoticeOfNoOwnPhrasesOffersToSetABoundary() {
        for (language, words, button) in [("ru", "Своих фраз нет", "Поставить границу"), ("en", "No phrases of your own", "Set a boundary")] {
            let text = UIText.of(language)
            let notice = PolkaSessionNotice.noOwnPhrases(text)
            XCTAssertEqual(notice.text, words)
            XCTAssertEqual(notice.offer, .setBoundary)
            XCTAssertEqual(notice.offer.map { text[$0.title] }, button)
            XCTAssertFalse(notice.bringsBack)
            XCTAssertNil(notice.detail, "no advice and no promise behind an (i)")
        }
        // One action a notice, each with its own words: the three ways back keep theirs.
        let russian = UIText.of("ru")
        XCTAssertEqual(russian[PolkaSessionNotice.Offer.undoPhrases.title], "Отменить")
        XCTAssertEqual(russian[PolkaSessionNotice.Offer.putLabelBack.title], "Вернуть")
        XCTAssertEqual(russian[PolkaSessionNotice.Offer.undoKeptFingers.title], "Вернуть")
        XCTAssertNil(PolkaSessionNotice(text: "Место снято").offer)
    }

    /// A sound's file refused on the recording's screen (review of PR 1, SHOULD 5): a short notice, and what happened
    /// with what will do instead, the intake's words, in its (i).
    func testASoundsRefusalIsAShortNoticeWithTheIntakesWordsInItsInfo() {
        for text in [UIText.of("ru"), UIText.of("en")] {
            for refusal in [RecordingIntake.Refusal.protected, .noSound, .unreadable, .noSpace] {
                let notice = PolkaSoundRefusal.notice(refusal, name: "Вальс.m4a", text)
                let words = PolkaSoundRefusal.words(refusal, name: "Вальс.m4a", text)
                XCTAssertTrue((2...4).contains(notice.text.split(separator: " ").count), notice.text)
                XCTAssertFalse(notice.text.hasSuffix("."), notice.text)
                XCTAssertEqual(notice.detail, words.what + " " + words.todo)
            }
        }
        XCTAssertEqual(PolkaSoundRefusal.notice(.noSpace, name: "", UIText.of("ru")).text, "Не хватает места")
    }
}
