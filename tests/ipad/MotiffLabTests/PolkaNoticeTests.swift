import XCTest
@testable import MotiffLab

/// The messages of a piece screen, the notes' or the recording's (kit rules, «Сообщение»; NE-20, NE-21): one line of words and its
/// action, in the height of the piece's line.
@MainActor
final class PolkaNoticeTests: XCTestCase {
    /// NE-20: a message with its action is no higher than the piece's line, so it stands on none of the notes, in both languages.
    func testAMessageIsAsHighAsThePiecesLine() {
        for text in [UIText.of("ru"), UIText.of("en")] {
            let label = PolkaSessionNotice(text: text["polkaPiece.label.removed"], offer: .putLabelBack)
            let added = PolkaPlaceWords(text: text).added(9, place: BarSpan(5, 9))
            for notice in [label, added] {
                let told = PolkaPieceTold(notice: notice, text: text, bringBack: {}, offer: notice.offer.map { PolkaAction(title: $0.title(text)) {} })
                for start in [PolkaSpace.md, PolkaPieceLeafToggle.room] {
                    let size = OfferedSize.of(PolkaOnLine(start: start, clears: true) { told }, width: PolkaSize.screenPortrait.width)
                    XCTAssertEqual(size.height, PolkaSize.stripRest, accuracy: 0.5, notice.text)
                }
                XCTAssertEqual(OfferedSize.of(told.polkaMessageBand(), width: PolkaSize.screenPortrait.width).height, PolkaSize.messageLine, accuracy: 0.5)
            }
        }
    }

    /// BP-08, BP-15: over the notes' own foot a message is a band from side to side.
    func testOverTheNotesAMessageIsABandFromSideToSide() {
        let size = OfferedSize.of(PolkaNotice(text: "Место теперь 1–9").environment(\.polkaMessageOverNotes, true), width: PolkaSize.screenPortrait.width)
        XCTAssertEqual(size.width, PolkaSize.screenPortrait.width, accuracy: 0.5)
        XCTAssertEqual(size.height, PolkaSize.messageLine, accuracy: 0.5)
    }

    /// What the (i) held before 29.12: what to do is in the line; bars in numerals are said to VoiceOver in words.
    func testTheLineSaysWhatToDo() {
        XCTAssertEqual(PolkaSessionNotice(text: "Файл не прочитался", detail: "Попробуйте ещё раз.").words, "Файл не прочитался. Попробуйте ещё раз.")
        XCTAssertEqual(PolkaSessionNotice(text: "Ноты готовы.", detail: "И ещё.").words, "Ноты готовы. И ещё.")
        let added = PolkaPlaceWords(text: UIText.of("ru")).added(9, place: BarSpan(5, 9))
        XCTAssertEqual(added.words, "Добавлен 9.")
        XCTAssertEqual(added.said, "Добавлен такт 9. Место: такты 5–9")
        let stopped = added.saying("Ускорение остановилось")
        XCTAssertEqual(stopped.words, "Добавлен 9. Ускорение остановилось")
        XCTAssertEqual(stopped.said, "Добавлен такт 9. Место: такты 5–9. Ускорение остановилось.")
    }

    /// Kit rules 108, «Стрелки на полке» (Andrei's answer 2 of 22.12): the shelf's arrows with no own phrases say
    /// «Своих фраз нет», the words alone. One action a notice, each with its own words: the three ways back keep theirs.
    func testANoticeHasOneButtonOrNone() {
        XCTAssertEqual(UIText.of("ru")["polkaPiece.noOwnPhrases"], "Своих фраз нет")
        XCTAssertEqual(UIText.of("en")["polkaPiece.noOwnPhrases"], "No phrases of your own")
        let russian = UIText.of("ru")
        XCTAssertEqual(PolkaSessionNotice.Offer.undoPhrases.title(russian), "Отменить")
        XCTAssertEqual(PolkaSessionNotice.Offer.putLabelBack.title(russian), "Вернуть")
        XCTAssertEqual(PolkaSessionNotice.Offer.putPhraseBack.title(russian), "Вернуть")
        XCTAssertNil(PolkaSessionNotice(text: "Место снято").offer)
    }

    /// A sound's file refused on the recording's screen: what happened and what will do instead, in one short line.
    func testASoundsRefusalSaysWhatWillDo() {
        for text in [UIText.of("ru"), UIText.of("en")] {
            for refusal in [RecordingIntake.Refusal.protected, .noSound, .unreadable, .noSpace] {
                let notice = PolkaSoundRefusal.notice(refusal, text)
                XCTAssertTrue((2...4).contains(notice.text.split(separator: " ").count), notice.text)
                XCTAssertFalse(notice.text.hasSuffix("."), notice.text)
                XCTAssertFalse((notice.detail ?? "").isEmpty, notice.text)
            }
        }
        XCTAssertEqual(PolkaSoundRefusal.notice(.noSpace, UIText.of("ru")).words, "Не хватает места. Освободите место на iPad и добавьте запись ещё раз.")
    }

    /// E-notice-2 (issue #1333): one message at a time on the line over the shelf; what would lie on the notes, or is not
    /// the PDF's, does not show.
    func testOneOfWhatLastsStandsOnTheLine() {
        func lasting(_ under: PolkaPieceLine.Under, zoomed: String? = nil, loading: Bool = false, trace: Bool = false, walk: Bool = false, moving: Bool = false) -> PolkaPieceLine.Lasting? {
            PolkaPieceLine.lasting(under, .init(moving: moving, zoomed: zoomed, loading: loading, trace: trace, walk: walk))
        }
        XCTAssertNil(lasting(.notes))
        XCTAssertEqual(lasting(.notes, trace: true), .trace)
        XCTAssertEqual(lasting(.notes, loading: true, trace: true), .soundLoading)
        XCTAssertEqual(lasting(.notes, zoomed: "160 %", loading: true, trace: true), .zoomed("160 %"))
        XCTAssertEqual(lasting(.row, zoomed: "160 %", trace: true), .zoomed("160 %"), "its button has no other place")
        XCTAssertNil(lasting(.row, loading: true, trace: true))
        XCTAssertEqual(lasting(.notes, loading: true, trace: true, walk: true), .walk)
        XCTAssertNil(lasting(.row, walk: true))
        XCTAssertEqual(lasting(.row, zoomed: "160 %", walk: true, moving: true), .moving, "the next tap is a label's new place")
        XCTAssertNil(lasting(.pdf, zoomed: "160 %", loading: true, trace: true), "the notes', which the PDF covers")
    }

    /// A popover opens under its control over the shelf; at the screen's foot, where nothing is under it, above.
    func testAPopoverStandsWhereItHasTheRoom() {
        let screen = PolkaSize.screenPortrait.height
        func control(over foot: CGFloat) -> CGRect { CGRect(x: 16, y: screen - foot - 48, width: 300, height: 48) }
        XCTAssertTrue(PolkaPopoverLayer.below(.top, source: control(over: PolkaSize.shelf), height: screen))
        XCTAssertFalse(PolkaPopoverLayer.below(.top, source: control(over: PolkaSpace.xl), height: screen))
        XCTAssertFalse(PolkaPopoverLayer.below(.bottom, source: control(over: PolkaSize.shelf), height: screen))
    }

    /// The place's panel, which is no modal popover, gives way to a modal one; else the first one shows.
    func testAModalPopoverShowsBeforeThePlacesPanel() {
        XCTAssertTrue(PolkaPopoverKey.nextShows(before: nil, next: false))
        XCTAssertTrue(PolkaPopoverKey.nextShows(before: false, next: true))
        XCTAssertFalse(PolkaPopoverKey.nextShows(before: false, next: nil))
        XCTAssertFalse(PolkaPopoverKey.nextShows(before: true, next: true))
    }
}
