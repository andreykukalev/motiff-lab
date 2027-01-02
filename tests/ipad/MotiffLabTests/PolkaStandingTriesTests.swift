import XCTest

@testable import MotiffLab

/// A try that stands in the piece in the place of what is written (brief 4.10.24; canvas B-34, B-38…B-40; #1148): what VoiceOver says of it, where the map and the shelf
/// say it stands, and the way back, on the kit's piece with music-core (tests/contracts/facade-answers/drafts.standing.json).
@MainActor
final class PolkaStandingTriesTests: XCTestCase {
    private let russian = UIText(language: "ru")

    /// The draft's sheet says of a try's card what a touch does, and once it stands there, how to bring back what is written.
    func testTheCardSaysWhatATouchDoes() throws {
        let standing: DraftLanesAnswer = try XCTUnwrap(FacadeAnswer.decode(DraftLanesAnswer.self, FacadeAnswerFixturesTests.answers("drafts.standing")[4].text, of: "drafts.lanes"))
        let rows = PolkaDraftRow.rows(of: standing, russian).map { $0.shown(.init(variant: $0.variant, document: 0, ids: "", lines: [], onsets: []), edited: [], russian) }
        XCTAssertEqual(rows.map(\.stands), [false, true])
        XCTAssertEqual(rows[0].card, "", "what is written has no card to press")
        XCTAssertEqual([rows[1].size, rows[1].card, rows[1].back], ["в пьесе", "Проба стоит в пьесе", "Вернуть написанное: проба «Chords» уйдёт с места в пьесе"])

        let tries: DraftLanesAnswer = try XCTUnwrap(FacadeAnswer.decode(DraftLanesAnswer.self, FacadeAnswerFixturesTests.answers("drafts.tries")[4].text, of: "drafts.lanes"))
        let cards = PolkaDraftRow.rows(of: tries, russian).map { $0.shown(.init(variant: $0.variant, document: 0, ids: "", lines: [], onsets: []), edited: [], russian) }
        XCTAssertEqual(cards[1].card, "Поставить в пьесу: проба 1. 4 × 3/8, как в пьесе")
        XCTAssertEqual([cards[1].why, cards[1].back], ["", ""])
        XCTAssertTrue(cards[2].card.hasPrefix("В пьесу не встанет: проба «Slow»"), cards[2].card)
        XCTAssertFalse(cards[2].why.isEmpty, "why it cannot stand there")
    }

    func testTheMapSaysWhereATryStands() {
        let phrases = [phrase(1, 0..<1_440), phrase(2, 1_440..<2_880)]
        let beats = BarBeats(marks: (1...4).map { BarBeats.Mark(at: Double(($0 - 1) * 720), place: BarBeat(bar: $0, beat: 1)) })
        XCTAssertEqual(PolkaStandingTries.where([720..<1_440], phrases: phrases, beats: beats, text: russian), ["Во фразе 1 стоит проба"])
        let across = PolkaStandingTries.where([720..<2_160], phrases: phrases, beats: beats, text: russian)
        XCTAssertEqual(across.count, 1)
        XCTAssertTrue(across[0].hasSuffix("стоит проба") && across[0].contains("2"), "over two phrases, by its bars: \(across)")
        XCTAssertEqual(PolkaStandingTries.where([], phrases: phrases, beats: beats, text: russian), [])
    }

    func testTheShelfSaysATryStandsAfterWhatIsHeard() {
        XCTAssertEqual(PolkaPieceShelfMiddle.state(chords: false, rhythm: false, hidden: false, tried: true).map { russian[$0] }, "стоит проба")
        XCTAssertEqual(PolkaPieceShelfMiddle.state(chords: false, rhythm: false, hidden: true, tried: true), "polkaPiece.hidden.chip")
    }

    func testOnlyAnOwnNameUnderTheBarsIsInTheMusiciansHand() {
        XCTAssertEqual(PolkaPieceShelfMiddle.under("ноты спрятаны", tried: false, lead: "+1", name: "тема"), .said("ноты спрятаны"))
        XCTAssertEqual(PolkaPieceShelfMiddle.under("стоит проба", tried: true, lead: nil, name: "тема"), .tried("стоит проба"))
        XCTAssertEqual(PolkaPieceShelfMiddle.under(nil, tried: false, lead: "+1", name: "тема"), .said("+1"))
        XCTAssertEqual(PolkaPieceShelfMiddle.under(nil, tried: false, lead: nil, name: "тема"), .name("тема"))
        XCTAssertNil(PolkaPieceShelfMiddle.under(nil, tried: false, lead: nil, name: nil))
        XCTAssertEqual(PolkaPieceShelfMiddle.over(.said("ноты спрятаны"), name: "Тема"), "Тема", "its name over what is on for it (B-41)")
        XCTAssertNil(PolkaPieceShelfMiddle.over(.name("Тема"), name: "Тема"), "its bars over its name")
        XCTAssertNil(PolkaPieceShelfMiddle.over(.said("+1"), name: nil))
    }

    /// Put in, the try is told to the page, and neither the app's chords nor its fingers are of the place; taken out, all is as before. The try stays in the draft.
    func testATryStandsUntilWhatIsWrittenComesBack() async throws {
        let kit = try await OpenedKitSession.open()
        defer { kit.close() }
        let session = kit.session, standing = session.tools.drafts.standing
        XCTAssertEqual(standing.tries, [], "a piece without one has nothing of it")
        let sources = SourcesController(piece: session.piece.id, file: nil)
        let added = await sources.change(.draftsAdd, ["bars": ["first": 1, "last": 2], "now": SourcesController.now()])
        let draft = try XCTUnwrap(added?["draft"] as? String), place = try XCTUnwrap(added?["place"] as? String)
        let tried = await sources.change(.draftsTry, ["draft": draft, "place": place, "octave": 1, "now": SourcesController.now()])
        let variant = try XCTUnwrap(tried?["variant"] as? String)
        await standing.read()
        XCTAssertEqual(standing.tries, [], "in the draft alone it does not stand in the piece")

        let drawn = session.score.renders.engravings
        let put = await sources.change(.draftsPutIn, ["draft": draft, "place": place, "variant": variant, "now": SourcesController.now()])
        XCTAssertNotNil(put)
        await standing.read()
        let one = try XCTUnwrap(standing.tries.first)
        XCTAssertEqual([one.draft, one.variant], [draft, variant])
        XCTAssertEqual(standing.over(one.ticks), one)
        XCTAssertNil(standing.over(Double(one.end)..<Double(one.end + 1)))
        XCTAssertTrue(session.tools.chords.tried(one.ticks) && session.score.fingering.tried(one.ticks) && session.tools.hiding.tried(one.ticks))

        // Another name is the plate's alone: the notes stay as they are engraved.
        await until { session.score.renders.engravings > drawn }
        let engraved = session.score.renders.engravings
        _ = await sources.change(.draftsTry, ["draft": draft, "place": place, "variant": variant, "name": "Тяжёлый бас", "now": SourcesController.now()])
        await standing.read()
        XCTAssertEqual(standing.tries.map(\.name), ["Тяжёлый бас"])
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(session.score.renders.engravings, engraved)

        // Deleting the draft takes it out; «Вернуть» puts it back.
        let drafts = session.tools.drafts
        await drafts.read()
        drafts.remove(try XCTUnwrap(drafts.listed?.first?.draft))
        await until { session.told.notice?.offer == .putDraftBack }
        XCTAssertEqual(standing.tries, [])
        drafts.putBack()
        await until { !standing.tries.isEmpty }
        XCTAssertEqual(standing.tries.map(\.notes), [one.notes])

        standing.takeOut(one)
        await until { standing.tries.isEmpty }
        XCTAssertEqual(standing.tries, [])
        let lanes = await PieceCore(piece: session.piece.id).draftLanes(draft, place: place).value
        XCTAssertEqual(lanes?.tries.map(\.variant), [variant], "it stays in the draft")
    }

    private func phrase(_ number: Int, _ span: Range<Double>) -> PhraseUnit {
        PhraseUnit(PhrasesAnswer.Phrase(number: number, name: nil, onset: span.lowerBound, end: span.upperBound, firstBar: 1, lastBar: 2, bar: 1, beat: 1,
                                        selectable: SpanAnswer(onset: span.lowerBound, end: span.upperBound), parts: [], splitLetters: []))
    }
}
