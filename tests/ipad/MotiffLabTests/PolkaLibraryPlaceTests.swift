import XCTest
@testable import MotiffLab

/// «Ваше место» of a library card where the place is one of the musician's own (kit rules 108, «Справа»; Andrei's
/// answer 3 of 22.12; canvas L2-01, B-12): a place that is exactly an own phrase or part goes by the musician's name
/// of it, without one by «Фраза 3» or «Часть 2а»; any other place by its bars in numerals. Read from the answers
/// music-core gives today (tests/contracts/facade-answers/project.card.json), so a field renamed there fails here.
final class PolkaLibraryPlaceTests: FacadeFixturesCase {
    private let russian = UIText.of("ru")
    private let english = UIText.of("en")

    private var piece: LibraryEntry {
        var made = LibraryEntry(url: URL(fileURLWithPath: "/pieces/Elise.motiff.json"), project: "Elise", title: "К Элизе",
                                composer: nil, tags: [], playlists: [], modified: Date(timeIntervalSince1970: 0))
        made.sources = [.notes]
        return made
    }

    private func cards() throws -> [PolkaPieceCard] {
        try FacadeAnswerFixturesTests.answers("project.card").map { try XCTUnwrap(PolkaPieceCard(answer: $0.text)) }
    }

    func off_testAnOwnPhraseGoesByItsNameAndAPartWithoutOneByItsLetter() throws {
        let cards = try cards()
        XCTAssertEqual(cards.count, 3)
        XCTAssertEqual(cards[0].stopped?.phrase, PolkaPieceCard.Phrase(number: "1", part: false, name: "тема"))
        XCTAssertEqual(cards[1].stopped?.phrase, PolkaPieceCard.Phrase(number: "2а", part: true, name: nil))
        XCTAssertNil(cards[2].stopped?.phrase, "bars that are no phrase and no part")

        let named = PolkaLibraryFactsWords.place(cards[0], entry: piece, text: russian)
        XCTAssertEqual(named, .own(kind: "Фраза 1", name: "тема",
                                   address: SaidWords(shown: "0.3–4.2", spoken: "с затакта по такт 4, долю 2")))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(named, text: russian), "тема")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(named, spoken: true, text: russian), "Фраза 1, тема, с затакта по такт 4, долю 2")

        let part = PolkaLibraryFactsWords.place(cards[1], entry: piece, text: russian)
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(part, text: russian), "Часть 2а")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(part, spoken: true, text: russian), "Часть 2а, с такта 4, доли 3, по такт 6, долю 2")

        let bars = try XCTUnwrap(cards[2].stopped)
        let other = PolkaLibraryFactsWords.place(cards[2], entry: piece, text: english)
        XCTAssertEqual(other, .bars(bars.address), "any other place: numerals")
        XCTAssertFalse(PolkaLibraryFactsWords.placeWords(other, text: english).contains("bar"))
        XCTAssertEqual(reported, [])
    }

    /// Canvas B-12: «К Элизе» with «тема» beside it, and at the end the bars, before how they were played.
    func off_testContinueHasThePhraseBesideTheTitleAndTheBarsAtTheEnd() {
        let theme = PolkaLibraryFactsWords.Place.own(kind: "Фраза 1", name: "тема", address: SaidWords(shown: "0.3–4.2", spoken: ""))
        let named = PolkaLibraryFactsWords.continuing(theme)
        XCTAssertEqual(named.beside, theme)
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(named.end, text: russian), "0.3–4.2")

        let part = PolkaLibraryFactsWords.continuing(.own(kind: "Часть 2а", name: nil, address: SaidWords(shown: "9.", spoken: "")))
        XCTAssertEqual(part.beside.map { PolkaLibraryFactsWords.placeWords($0, text: russian) }, "Часть 2а")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(part.end, text: russian), "9.")

        for other in [PolkaLibraryFactsWords.Place.bars(SaidWords(shown: "10–13", spoken: "")), .at("начало")] {
            XCTAssertNil(PolkaLibraryFactsWords.continuing(other).beside, "nothing beside the title")
            XCTAssertEqual(PolkaLibraryFactsWords.continuing(other).end, other)
        }
    }

    func off_testAPhraseWithoutANameIsSaidByItsNumberInBothLanguages() {
        var card = PolkaPieceCard(answer: #"{"card": {"key": null, "meter": null, "tempo": null, "stopped": null}}"#)
        card?.stopped = PolkaPieceCard.Stopped(address: SaidWords(shown: "9–12", spoken: "такты 9–12"), start: false,
                                               phrase: PolkaPieceCard.Phrase(number: "3", part: false, name: nil))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), text: russian), "Фраза 3")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(PolkaLibraryFactsWords.place(card, entry: piece, text: english), text: english), "Phrase 3")
        // A recording without notes keeps its time, a piece at its start its «начало»: the card's phrase changes neither.
        card?.stopped = PolkaPieceCard.Stopped(address: SaidWords(shown: "1.", spoken: "такт 1"), start: true)
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .at("начало"))
    }
}
