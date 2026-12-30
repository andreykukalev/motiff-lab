import XCTest

@testable import MotiffLab

/// The places of a question over the open piece (canvas NT-14, NT-15; #1450): their names, what «+» offers, the notes' tint,
/// and what of them goes with a question, on a session wired as the screen wires it over the kit's piece with three phrases.
@MainActor
final class PolkaAskedPlacesTests: XCTestCase {
    private var kit: OpenedKitSession!
    private var session: PolkaPieceSession { kit.session }
    private var desk: AssistantDesk { session.tools.assistant.desk }
    private var assistant: PolkaPieceAssistant { PolkaPieceAssistant(session) }
    /// The places the page was last told to tint.
    private var tinted: [Range<Double>] = []

    override func setUp() async throws {
        kit = try await OpenedKitSession.open()
        (session.score.scorePage as? RecordingScorePage)?.called = { [weak self] command, argument in
            guard command == .asked, let places = (argument as? [String: Any])?["places"] as? [[String: Double]] else { return }
            self?.tinted = places.map { $0["start"]!..<$0["end"]! }
        }
        await session.phrases.bookmarks.kept.load(piece: session.piece.id)
    }

    override func tearDown() async throws {
        kit.close()
        kit = nil
    }

    private func phrase(_ number: Int) -> PhrasePlace { PhrasePlace(unit: kit.units[number - 1]) }
    private func choose(_ place: Range<Double>) async { await session.score.select(place.lowerBound, place.upperBound, replaces: true) }

    func testTheQuestionFollowsTheNotesUntilThereAreTwoPlaces() async throws {
        XCTAssertEqual(assistant.about, "Вся пьеса")
        XCTAssertEqual(assistant.prompt(more: false), "Спросите о пьесе")
        await choose(phrase(1).span)
        XCTAssertEqual(assistant.places.map(\.shown.name), ["Фраза 1"])
        XCTAssertEqual(assistant.prompt(more: false), "Спросите об этом месте")
        await choose(phrase(2).span)
        XCTAssertEqual(assistant.places.map(\.shown.name), ["Фраза 2"])
        XCTAssertEqual(PolkaAskedPlaces(session).freePhrases.map(\.shown.name), ["Фраза 1", "Фраза 3"])

        desk.place { $0.add(phrase(1).ticks) }
        await choose(phrase(3).span)
        XCTAssertEqual(assistant.places.map(\.shown.name), ["Фраза 2", "Фраза 1"])
        XCTAssertEqual(assistant.prompt(more: false), "Спросите об этих местах")
        XCTAssertEqual(assistant.about.components(separatedBy: "; ").count, 2)

        assistant.begin()
        XCTAssertEqual(assistant.places.map(\.shown.name), ["Фраза 3"], "another conversation begins with the chosen place")
    }

    func testAPlaceGoesByTheNameTheMusicianGave() async throws {
        let bars = 6720.0..<8640.0
        _ = await session.phrases.bookmarks.kept.add(bars, name: "трудный поворот")
        let free = PolkaAskedPlaces(session).freeBookmarks
        XCTAssertEqual(free.map(\.shown.name), ["трудный поворот"])
        await choose(phrase(1).span)
        desk.place { places in
            places.whole()
            places.add(free[0].ticks)
        }
        XCTAssertEqual(assistant.prompt(more: false), "Спросите о «трудный поворот»")
        XCTAssertEqual(PolkaAskedPlaces(session).freeBookmarks, [], "attached, it is no longer offered")
    }

    func testThePlacesAreTintedInTheNotesWhileThePanelIsOpen() async throws {
        await choose(phrase(1).span)
        desk.place { $0.add(phrase(2).ticks) }
        session.score.shown = true
        XCTAssertEqual(tinted, [], "the panel is closed")
        session.tools.askedInNotes.open.send(true)
        XCTAssertEqual(tinted, [phrase(2).ticks], "the chosen place has its own band")
        await choose(phrase(3).span)
        XCTAssertEqual(tinted, [phrase(1).span, phrase(2).ticks])
        session.tools.askedInNotes.open.send(false)
        XCTAssertEqual(tinted, [])
    }

    /// «Отметить в нотах»: the next place chosen in the notes joins the question.
    func testThePlaceMarkedInTheNotesJoinsTheQuestion() async throws {
        await choose(phrase(1).span)
        assistant.mark()
        XCTAssertTrue(desk.places.marking)
        await choose(phrase(3).span)
        XCTAssertFalse(desk.places.marking)
        XCTAssertEqual(desk.places.attached, [phrase(1).span, phrase(3).span])
    }

    /// The notes of every place attached go, and with the whole piece all its notes; a place that is gone is said.
    func testTheQuestionSendsItsPlaces() async throws {
        func context(_ places: [Range<Double>], _ question: String = "Чем они похожи?") async -> JSONValue? {
            let ask = AssistantAsk(piece: session.piece.id, places: places, scope: "", language: "ru", relay: AssistantFixture.signedOut)
            return await AssistantAsker.context(piece: session.piece.id, asked: ask.fields(question), place: nil)
        }
        func bars(_ places: [Range<Double>]) async -> [Int] {
            let part = await context(places)?["layers"]?["notes"]?.items.first { $0["part"]?.string == "attached.notes" }
            return part?["items"]?.items.compactMap { $0["bar"]?.int } ?? []
        }
        let two = await bars([phrase(1).ticks, phrase(3).ticks])
        let whole = await bars([])
        XCTAssertFalse(two.isEmpty)
        XCTAssertGreaterThan(whole.count, two.count)
        XCTAssertTrue(Set(two).isSubset(of: whole))
        let gone = await context([9_000_000..<9_001_920])
        XCTAssertNil(gone)

        let naming = await context([phrase(1).ticks], "Чем это отличается от тактов 6–7?")
        XCTAssertEqual(AssistantAsker.named(in: try XCTUnwrap(naming)), [6...7])
        let plain = await context([phrase(1).ticks])
        XCTAssertNil(AssistantAsker.named(in: try XCTUnwrap(plain)))
    }

    func testAKeptQuestionSaysWhatItWasAbout() {
        var exchange = AssistantExchange(id: "e1", question: "Чем это отличается от 17–20?", scope: "Фраза 1, такты 1–8")
        XCTAssertEqual(PolkaPieceAssistant.about(exchange, session.text), "Фраза 1, такты 1–8")
        exchange.named = [17...20]
        XCTAssertEqual(PolkaPieceAssistant.about(exchange, session.text), "Фраза 1, такты 1–8; такты 17–20")
    }
}
