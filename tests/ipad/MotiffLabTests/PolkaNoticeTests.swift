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

    /// Kit rules 108, «Стрелки на полке» (Andrei's answer 2 of 22.12): the shelf's arrows with no own phrases say
    /// «Своих фраз нет», the words alone; «Повтор» with no place says «Место не
    /// выбрано» with one button (answer 6 of 23.12), or how a place is chosen where there is nothing to offer.
    func testTheNoticesOfWhatIsMissingHaveOneButtonOrNone() throws {
        let answer = #"{"phrases": [{"number": 2, "name": null, "onset": 1920, "end": 3840, "selectable": {"onset": 1920, "end": 3840}, "#
            + #""firstBar": 2, "lastBar": 2, "bar": 2, "beat": 1, "parts": [], "splitLetters": ["а", "б"]}], "remembered": null, "#
            + #""state": {"ends": [], "cuts": [], "names": [], "partNames": [], "remembered": null}, "sections": []}"#
        let own = PhrasePlace(unit: try XCTUnwrap(PiecePhrases(answer: answer)?.unit(at: 2000)))
        for (language, phrases, place, button) in [("ru", "Своих фраз нет", "Место не выбрано", "Выбрать фразу 2"),
                                                   ("en", "No phrases of your own", "No place chosen", "Choose phrase 2")] {
            let text = UIText.of(language)
            XCTAssertEqual(text["polkaPiece.noOwnPhrases"], phrases)

            let inPhrase = PolkaSessionNotice.noPlace(text, choose: .init(ticks: own.span, title: own.chooseTitle(text), spoken: "spoken"))
            XCTAssertEqual(inPhrase.text, place)
            XCTAssertEqual(inPhrase.offer, .choosePlace(1920..<3840, title: button))
            XCTAssertEqual(inPhrase.offer?.title(text), button)
            XCTAssertFalse(inPhrase.bringsBack)
            XCTAssertNil(inPhrase.detail)
            let nothing = PolkaSessionNotice.noPlace(text, choose: nil)
            XCTAssertNil(nothing.offer)
            XCTAssertEqual(nothing.detail, text["polkaPiece.strip.noPlace.how"])
        }
        // One action a notice, each with its own words: the three ways back keep theirs.
        let russian = UIText.of("ru")
        XCTAssertEqual(PolkaSessionNotice.Offer.undoPhrases.title(russian), "Отменить")
        XCTAssertEqual(PolkaSessionNotice.Offer.putLabelBack.title(russian), "Вернуть")
        XCTAssertEqual(PolkaSessionNotice.Offer.undoKeptFingers.title(russian), "Вернуть")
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

    /// E-notice-2 (issue #1333): one strip of paper at a time on the line over the shelf; what would lie on the notes, or is not
    /// the PDF's, does not show.
    func testOneOfWhatLastsStandsOnTheLine() {
        func lasting(_ under: PolkaPieceLine.Under, zoomed: String? = nil, loading: Bool = false, trace: Bool = false, fromStart: Bool = false,
                     walk: Bool = false) -> PolkaPieceLine.Lasting? {
            PolkaPieceLine.lasting(under, .init(zoomed: zoomed, loading: loading, trace: trace, fromStart: fromStart, walk: walk))
        }
        XCTAssertNil(lasting(.notes))
        XCTAssertEqual(lasting(.notes, trace: true), .trace)
        XCTAssertEqual(lasting(.notes, loading: true, trace: true), .soundLoading)
        XCTAssertEqual(lasting(.notes, zoomed: "160 %", loading: true, trace: true), .zoomed("160 %"))
        XCTAssertEqual(lasting(.fingers, zoomed: "160 %", trace: true), .zoomed("160 %"), "its button has no other place")
        XCTAssertNil(lasting(.fingers, loading: true, trace: true))
        XCTAssertEqual(lasting(.notes, loading: true, trace: true, fromStart: true), .fromStart, "the way back has no other place")
        XCTAssertEqual(lasting(.notes, trace: true, fromStart: true, walk: true), .walk)
        XCTAssertNil(lasting(.fingers, fromStart: true, walk: true))
        XCTAssertNil(lasting(.pdf, zoomed: "160 %", loading: true, trace: true), "the notes', which the PDF covers")
    }

    /// A notice's explanation opens under it, over the shelf; over the clean paper's foot, where nothing is under it, above.
    func testAPopoverStandsWhereItHasTheRoom() {
        let screen = PolkaSize.screenPortrait.height
        func notice(over foot: CGFloat) -> CGRect { CGRect(x: 16, y: screen - foot - 48, width: 300, height: 48) }
        XCTAssertTrue(PolkaPopoverLayer.below(.top, source: notice(over: PolkaSize.shelf), height: screen))
        XCTAssertFalse(PolkaPopoverLayer.below(.top, source: notice(over: PolkaSpace.xl), height: screen))
        XCTAssertFalse(PolkaPopoverLayer.below(.bottom, source: notice(over: PolkaSize.shelf), height: screen))
    }

    /// The place's panel, which is no modal popover, gives way to a notice's explanation; else the first one shows.
    func testAModalPopoverShowsBeforeThePlacesPanel() {
        XCTAssertTrue(PolkaPopoverKey.nextShows(before: nil, next: false))
        XCTAssertTrue(PolkaPopoverKey.nextShows(before: false, next: true))
        XCTAssertFalse(PolkaPopoverKey.nextShows(before: false, next: nil))
        XCTAssertFalse(PolkaPopoverKey.nextShows(before: true, next: true))
    }

    /// Issue #1333: what a lasting notice of the notes explains is read whole under it, in the popover's room over a shelf of
    /// one row; the words wrap though a popover offers its content no width, and a narrow window's room is kept to.
    func testANoticesExplanationStandsWholeOverTheShelf() {
        let room = PolkaSize.shelf - 4 * PolkaSpace.sm
        for text in [UIText.of("ru"), UIText.of("en")] {
            for key in ["polkaPiece.trace.more", "polkaPiece.zoomed.more", "polkaPiece.soundLoading.more"] {
                let size = OfferedSize.of(PolkaNoticeDetail(detail: text[key]), width: nil)
                XCTAssertLessThanOrEqual(size.width, PolkaMeasure.labelPopoverWidth, key)
                XCTAssertLessThanOrEqual(size.height, room, key)
            }
            let narrow = OfferedSize.of(PolkaNoticeDetail(detail: text["polkaPiece.trace.more"]).environment(\.polkaPopoverWidth, 280), width: nil)
            XCTAssertLessThanOrEqual(narrow.width, 280)
            XCTAssertGreaterThan(narrow.height, OfferedSize.of(PolkaNoticeDetail(detail: text["polkaPiece.zoomed.more"]), width: nil).height)
        }
    }
}
