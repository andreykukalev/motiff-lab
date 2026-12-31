import XCTest

@testable import MotiffLab

/// What stands on a draft's sheet beside its tries (canvas DR-12, DR-14, B-50…B-53): an accompaniment, an offer that is not in the draft yet, and the
/// piece's recording, from what music-core answers on the example piece (tests/contracts/facade-answers).
@MainActor
final class PolkaDraftOffersTests: XCTestCase {
    private let text = UIText(language: "en")

    /// The answer number `index` of the `call`s of a fixture.
    private func answer<Answer: Decodable>(_ fixture: String, _ call: String, _ index: Int = 0) throws -> Answer {
        try XCTUnwrap(FacadeAnswer.decode(Answer.self, FacadeAnswerFixturesTests.answers(fixture, call: call)[index].text, of: call))
    }

    private func shown(_ row: PolkaDraftRow) -> DraftSheetShown.Row {
        row.shown(DraftNotationAnswer.Row(variant: row.variant, document: 0, ids: "", staves: 2, lines: [], onsets: []), edited: [], text)
    }

    func testAPatternShownBeforeItIsPut() throws {
        let offer = DraftOffer.accompaniment("boogie", of: "v_0001")
        let rows = PolkaDraftRow.rows(of: try answer("drafts.accompaniment", "drafts.lanes"), offer: offer, text)
        XCTAssertEqual(rows.map(\.title), ["As written", "Boogie-woogie"])
        XCTAssertEqual(rows[1].detail, "not in the draft yet")
        XCTAssertEqual(rows[1].offer, offer)
        XCTAssertEqual(rows[1].actions, [], "it is not the draft's yet")
        XCTAssertEqual(PolkaDraftShelf.place(of: rows[1], bars: BarSpan(1, 4), text), .bars(name: "Boogie-woogie", bars: "4 × 4/4"))
        let row = shown(rows[1])
        XCTAssertTrue(row.offer)
        XCTAssertTrue(row.apart)
        XCTAssertEqual(row.chords.map(\.sign), ["silence", "Am", "E", "Am"])
        XCTAssertEqual(row.chords[1].spoken, "The chord of bar 2: Am", "nothing to change in what is only offered")
    }

    func testAnAccompanimentPutIsATryWithItsChords() throws {
        let rows = PolkaDraftRow.rows(of: try answer("drafts.accompaniment", "drafts.lanes", 1), text)
        let row = try XCTUnwrap(rows.last)
        XCTAssertEqual(row.title, "Boogie-woogie")
        XCTAssertEqual(row.detail, "accompaniment on the place's chords")
        XCTAssertEqual(PolkaDraftShelf.place(of: row, bars: BarSpan(1, 4), text), .bars(name: "Boogie-woogie", bars: "try 2 · 4 × 4/4"))
        XCTAssertTrue(row.actions.contains(.remove))
        XCTAssertEqual(shown(row).chords.map(\.spoken).first, "The chord of bar 1: silence. Change")
        XCTAssertEqual(shown(row).chords.map(\.silent), [true, false, false, false])
    }

    func testEveryPatternIsOfferedWithItsPicture() throws {
        let patterns: DraftAccompanimentsAnswer = try answer("drafts.accompaniment", "drafts.accompaniments")
        XCTAssertNil(patterns.reason)
        XCTAssertEqual(patterns.styles.map(\.style), ["boogie", "stride", "alberti", "backbeat"])
        XCTAssertEqual(patterns.styles.filter(\.own).map(\.style), ["alberti"], "in the place's own meter")
        XCTAssertTrue(patterns.styles.allSatisfy { !$0.bar.notes.isEmpty && $0.bar.notes.allSatisfy { $0.count == 3 } })
        XCTAssertEqual(patterns.qualities.first { $0.quality == "minor" }?.suffix, "m")
    }

    /// The proposal under an answer carries what the sheet shows and what `drafts.try` puts, both the engine's.
    func testTheAssistantsProposalIsAnOffer() throws {
        let call = try XCTUnwrap(FacadeAnswerFixturesTests.answers("drafts.accompaniment", call: "drafts.call").first)
        let chat = AssistantChat(id: "c", started: Date(), updated: Date()).asking("A stride for this?")
            .called([AssistantToolCall(id: "t", name: "place.accompaniment", arguments: .object(["style": .string("stride")]))])
            .resulted([AssistantToolOutcome(id: "t", name: "place.accompaniment", content: try XCTUnwrap(JSONValue.parse(call.text)))])
        let proposal = try XCTUnwrap(AssistantPlaceProposal.offers(in: chat).first)
        XCTAssertEqual(proposal.title, "Stride")
        XCTAssertEqual(proposal.shown?.foundation["accompaniment"] as? String, "stride")
        XCTAssertEqual(proposal.shown?.foundation["assistant"] as? Bool, true)
        var exchange = AssistantExchange(id: "e", question: "", scope: "")
        exchange.proposals = [proposal]
        exchange.decide(proposal.id, .accepted)
        XCTAssertEqual(exchange.proposals?.first?.state, .accepted)
        XCTAssertEqual(try JSONDecoder().decode(AssistantExchange.self, from: JSONEncoder().encode(exchange)), exchange)
    }

    func testTheRecordingBesideIsItsSoundOrARow() throws {
        let sound: DraftLanesAnswer = try answer("drafts.beside", "drafts.lanes"), notes: DraftLanesAnswer = try answer("drafts.beside", "drafts.lanes", 1)
        XCTAssertEqual(sound.recording?.ms, .init(from: 30500, to: 34500))
        XCTAssertEqual(PolkaDraftRow.rows(of: sound, text).map(\.title), ["Try 1"])
        let rows = PolkaDraftRow.rows(of: notes, text)
        XCTAssertEqual(rows.map(\.title), ["Try 1", "Recording"])
        XCTAssertTrue(rows[1].heard)
        XCTAssertEqual(PolkaDraftChoice.settled(on: [nil, "gone"], in: rows), rows[0].variant, "the draft opens on the try, not on the recording's notes")
        XCTAssertEqual(PolkaDraftChoice.settled(on: [nil, rows[1].variant], in: rows), rows[1].variant, "chosen, it stays")
        XCTAssertFalse(rows[1].kept)
        XCTAssertEqual(shown(rows[1]).more, "")
        XCTAssertFalse(shown(rows[1]).written)
    }

    /// The stretch with some of the recording round it, never before its start; without a stretch no wave yet, and nothing to play.
    func testTheRecordingsRowOnTheSheet() throws {
        let draft = PolkaDraftSound(piece: -1, draft: "d_0001"), beside = PolkaDraftBeside(sheet: PolkaDraftSheet(), under: draft, text: text)
        XCTAssertNil(beside.shown)
        beside.take((try answer("drafts.beside", "drafts.lanes") as DraftLanesAnswer).recording)
        let row = try XCTUnwrap(beside.shown)
        XCTAssertEqual(row.detail, "0:30–0:34")
        XCTAssertEqual(row.shown, .init(from: 30000, to: 35000))
        XCTAssertEqual(row.stretch, .init(from: 30500, to: 34500))
        XCTAssertEqual(row.pro, "", "its notes are recognised")
        XCTAssertEqual(row.wave, [])
        beside.close()
        draft.close()
    }

    /// The model counts the place's bars from its first; the musician sees the piece's.
    func testAnAnswerInADraftNamesTheBarsOverTheNotes() throws {
        let context = try XCTUnwrap(JSONValue.parse(#"{"question": {"about": "draft", "seenFirst": 9}, "bars": {"from": 1, "to": 8}}"#))
        XCTAssertEqual(AssistantAnswer.shift(in: context), 8)
        XCTAssertEqual(AssistantAnswer.shift(in: .object([:])), 0)
        XCTAssertEqual(AssistantAnswer.seen("2.3–4, 3/8", by: 8), "10.3–12, 3/8")
        XCTAssertEqual(AssistantAnswer.seen("5.", by: 8), "13.")
        let place = AssistantAnswer.Place(from: 2, to: 4)
        let answer = AssistantAnswer(said: nil, lead: [.init(text: "bars 2–4", bars: place), .init(text: " in 3 voices")], more: [.places([place])], sources: [], missing: [],
                                     parts: [.init(heading: "", source: .notes, blocks: [], actions: [.play(label: "Listen to 2–4", bars: place)])], actions: nil, facts: [], terms: [])
        let seen = answer.seen(by: 8)
        XCTAssertEqual(seen.lead.map(\.text), ["bars 10–12", " in 3 voices"])
        XCTAssertEqual(seen.lead[0].bars, .init(from: 10, to: 12))
        XCTAssertEqual(seen.listed.map(\.text), ["10–12"])
        XCTAssertEqual(seen.parts[0].actions, [.play(label: "Listen to 10–12", bars: .init(from: 10, to: 12))])
        XCTAssertEqual(answer.seen(by: 0), answer)
    }
}
