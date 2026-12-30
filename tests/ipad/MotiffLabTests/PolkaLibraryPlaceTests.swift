import XCTest
@testable import MotiffLab

/// «Место» of a library row where the place is one of the musician's own (kit rules, «Библиотека: плотный список»; Andrei's
/// answer 3 of 22.12; canvas L2-01): a place that is exactly an own phrase or part goes by the musician's name
/// of it, without one by «Фраза 3» or «Часть 2а»; any other place by its bars. Read from the answers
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

    func testAnOwnPhraseGoesByItsNameAndAPartWithoutOneByItsLetter() throws {
        let cards = try cards()
        XCTAssertEqual(cards.count, 3)
        XCTAssertEqual(cards[0].stopped?.phrase, PolkaPieceCard.Phrase(number: "1", part: false, name: "тема"))
        XCTAssertEqual(cards[1].stopped?.phrase, PolkaPieceCard.Phrase(number: "2а", part: true, name: nil))
        XCTAssertNil(cards[2].stopped?.phrase, "bars that are no phrase and no part")

        let named = PolkaLibraryFactsWords.place(cards[0], entry: piece, text: russian)
        XCTAssertEqual(named, .own(kind: "Фраза 1", name: "тема",
                                   address: SaidWords(shown: "0.3–4.2", spoken: "с затакта по такт 4, долю 2")))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(named, text: russian), "Тема", "with a capital, as every place begins")
        XCTAssertEqual(PolkaLibraryFactsWords.spoken(named, text: russian), "место: Фраза 1, тема, с затакта по такт 4, долю 2")

        let part = PolkaLibraryFactsWords.place(cards[1], entry: piece, text: russian)
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(part, text: russian), "Часть 2а")
        XCTAssertEqual(PolkaLibraryFactsWords.spoken(part, text: russian), "место: Часть 2а, с такта 4, доли 3, по такт 6, долю 2")

        let bars = try XCTUnwrap(cards[2].stopped)
        let other = PolkaLibraryFactsWords.place(cards[2], entry: piece, text: english)
        XCTAssertEqual(other, .bars(bars.address), "any other place: its bars")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(other, text: english), "b. " + bars.address.shown)
        XCTAssertEqual(reported, [])
    }

    func testAPhraseWithoutANameIsSaidByItsNumberInBothLanguages() {
        var card = PolkaPieceCard(answer: #"{"card": {"key": null, "meter": null, "tempo": null, "stopped": null}}"#)
        card?.stopped = PolkaPieceCard.Stopped(address: SaidWords(shown: "9–12", spoken: "такты 9–12"), start: false,
                                               phrase: PolkaPieceCard.Phrase(number: "3", part: false, name: nil))
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), text: russian), "Фраза 3")
        XCTAssertEqual(PolkaLibraryFactsWords.placeWords(PolkaLibraryFactsWords.place(card, entry: piece, text: english), text: english), "Phrase 3")
        // A recording without notes keeps its time, a piece at its start its «Начало»: the card's phrase changes neither.
        card?.stopped = PolkaPieceCard.Stopped(address: SaidWords(shown: "1.", spoken: "такт 1"), start: true)
        XCTAssertEqual(PolkaLibraryFactsWords.place(card, entry: piece, text: russian), .at(SaidWords(shown: "Начало", spoken: "Начало")))
    }
}
