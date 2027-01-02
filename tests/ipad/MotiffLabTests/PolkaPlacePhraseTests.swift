import XCTest

@testable import MotiffLab

/// «Фраза» in the place's panel (`PolkaPlacePhrase.swift`, `PolkaPiecePhrases.make` and `remove`; canvas F-14…F-16; #1430,
/// #1431): what it offers for a place in empty music, over a phrase and across their borders, and the two edits with their
/// way back. Which phrases music-core makes of them are its own tests' (`OwnPhrasesApartTests`).
@MainActor
final class PolkaPlacePhraseTests: XCTestCase {
    private let russian = UIText(language: "ru")

    private var kit: OpenedKitSession!
    private var session: PolkaPieceSession { kit.session }

    override func setUp() async throws {
        kit = try await OpenedKitSession.open(sound: false)
    }

    override func tearDown() async throws {
        kit.close()
        kit = nil
    }

    /// The first of the kit's phrases taken away: 2880–5760 is phrase 1 and 5760–10560 phrase 2.
    private func freeTheStart() async {
        let done = await session.score.phraseSigns.editPhrases(facadeRequest(["unmake": 0]))
        XCTAssertTrue(done)
    }

    private func units() -> [[Double]] {
        (session.score.selectionModel.phrases?.units ?? []).map { [$0.onset, $0.end] }
    }

    func testAPlaceIsFreeAPhraseInsideOneOrOverSome() async throws {
        await freeTheStart()
        let phrases = try XCTUnwrap(session.score.selectionModel.phrases).units
        func place(_ from: Double, _ to: Double) -> PolkaPlacePhrase { PolkaPlacePhrase(of: from..<to, among: phrases) }
        XCTAssertEqual(place(0, 1440), .free(number: 1, before: true), "nearer the beginning than any: the first, the old first the second")
        XCTAssertEqual(place(1440, 2880), .free(number: 1, before: true), "up to the phrase after it")
        XCTAssertEqual(place(10560, 12000), .free(number: 3, before: false))
        XCTAssertEqual(PolkaPlacePhrase(of: 4320..<5760, among: []), .free(number: 1, before: false))
        XCTAssertEqual(place(phrases[0].selectableOnset, phrases[0].selectableEnd), .own(phrases[0]))
        XCTAssertEqual(place(2880, 4320), .inside(1))
        XCTAssertEqual(place(4320, 7200), .over(1...2))
        XCTAssertEqual(place(1440, 4320), .over(1...1))
        XCTAssertEqual(place(0, 12000), .over(1...2), "all of both and more")
    }

    /// «Разделить здесь» at the cursor (#1446): one phrase becomes two and the numbers after it move on, told with «Отменить», which makes
    /// it one again. Where a phrase ends already nothing changes and nothing is told.
    func testAPhraseIsDividedAtTheCursorAndPutBack() async throws {
        let before = units()
        let phrases = try XCTUnwrap(session.score.selectionModel.phrases)
        let onsets = [before[1][0], before[1][0] + 1920, before[1][1]]
        XCTAssertTrue(phrases.divides(at: before[1][0] + 1440, onsets: onsets))
        XCTAssertFalse(phrases.divides(at: before[1][0], onsets: onsets), "its first note opens it already")
        XCTAssertFalse(phrases.divides(at: before[1][0] + 1930, onsets: onsets), "past its last note")
        let at = before[1][0] + 1440
        XCTAssertTrue(session.score.phraseSigns.tapped(.phraseBoundary(at: at, remove: false)))
        await until { self.units().count == before.count + 1 }
        let now = units()
        guard now.count == before.count + 1 else { return XCTFail("\(now) of \(before)") }
        XCTAssertGreaterThanOrEqual(now[2][0], at, "the first note from the cursor on opens the new phrase")
        XCTAssertEqual(now, [before[0], [before[1][0], now[2][0]], [now[2][0], before[1][1]]] + Array(before[2...]))
        await until { self.session.told.notice != nil }
        XCTAssertEqual(session.told.notice?.offer, .undoPhrases)
        session.phrases.undoEdit()
        await until { self.units() == before }
        XCTAssertEqual(units(), before)

        await until { self.session.told.notice?.offer != .undoPhrases }
        session.phrases.editBoundary(.set(before[1][0]))
        try await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(units(), before)
        XCTAssertNotEqual(session.told.notice?.offer, .undoPhrases, "nothing was set, so nothing is told")
    }

    /// With the pencil's tool on, whose «Отменить» is in its panel, nothing stands over the shelf (B-17); put away, it is told there.
    func testWithThePencilABoundaryIsToldToVoiceOverAlone() async {
        let before = units(), at = before[1][0] + 1440
        session.phrases.setPencil(true)
        session.phrases.editBoundary(.set(at))
        await until { self.units().count == before.count + 1 }
        session.phrases.stepEdit(redo: false)
        await until { self.units() == before }
        XCTAssertEqual(units(), before)
        XCTAssertNil(session.told.notice)
        session.phrases.setPencil(false)
        session.phrases.editBoundary(.set(at))
        await until { self.session.told.notice != nil }
        XCTAssertEqual(session.told.notice?.offer, .undoPhrases)
    }

    /// The place's panel answers over the shelf with the pencil's tool on too (F-11, F-16): only the boundaries are silent there, and
    /// one set after it takes its «Вернуть» off, which would take back the boundary.
    func testWithThePencilAPhraseTakenAwayFromThePanelIsTold() async throws {
        session.phrases.setPencil(true)
        let middle = try XCTUnwrap(session.score.selectionModel.phrases?.units[1])
        session.phrases.remove(middle)
        await until { self.session.told.notice != nil }
        XCTAssertEqual(session.told.notice?.offer, .putPhraseBack)
        let before = units()
        session.phrases.editBoundary(.set(before[0][0] + 1440))
        await until { self.units().count == before.count + 1 && self.session.told.notice == nil }
        XCTAssertEqual(units().count, before.count + 1)
        XCTAssertNil(session.told.notice)
    }

    /// The panel says why no phrase is made, and that a name can be given.
    func testAPlaceThatCannotBeAPhraseSaysWhy() {
        XCTAssertNil(PolkaPlacePhrase.free(number: 1, before: false).refusal(russian))
        XCTAssertEqual(PolkaPlacePhrase.inside(2).refusal(russian), "внутри фразы 2, а дать имя можно")
        XCTAssertEqual(PolkaPlacePhrase.over(1...1).refusal(russian), "задевает фразу 1, а дать имя можно")
        XCTAssertEqual(PolkaPlacePhrase.over(1...2).refusal(russian), "задевает фразы 1 и 2, а дать имя можно")
        XCTAssertEqual(PolkaPlacePhrase.over(2...4).refusal(russian), "задевает фразы 2–4, а дать имя можно")
    }

    /// Bars in empty music made a phrase: nothing beside it is marked, the later ones count one more, «Отменить» takes it back.
    func testAPlaceIsMadeAPhraseAndTakenBack() async throws {
        await freeTheStart()
        session.phrases.make(ScoreSelection(onset: 0, end: 1440, firstBar: 0, lastBar: 2))
        await until { self.session.told.notice != nil }
        XCTAssertEqual(units(), [[0, 1440], [2880, 5760], [5760, 10560]])
        XCTAssertEqual(session.told.notice?.text, session.text.format("polkaPiece.makePhrase.done", "1"))
        XCTAssertEqual(session.told.notice?.offer, .undoPhrases)
        session.phrases.undoEdit()
        await until { self.units().count == 2 }
        XCTAssertEqual(units(), [[2880, 5760], [5760, 10560]])
    }

    /// The middle one of three taken away: the two beside it are as they were, and «Вернуть» brings it back with its name.
    func testAPhraseTakenAwayComesBackWithItsName() async throws {
        let all = units()
        let named = await session.score.phraseSigns.editPhrases(facadeRequest(["name": ["at": Int(all[1][0]), "part": false, "name": "тема"] as [String: Any]]))
        XCTAssertTrue(named)
        let middle = try XCTUnwrap(session.score.selectionModel.phrases?.units[1])
        XCTAssertEqual(middle.name, "тема")

        session.phrases.remove(middle)
        await until { self.session.told.notice != nil }
        XCTAssertEqual(units(), [all[0], all[2]])
        XCTAssertEqual(session.told.notice?.text, session.text.format("polkaPiece.phrase.removed", "2"))
        XCTAssertEqual(session.told.notice?.offer, .putPhraseBack)

        session.phrases.putPhraseBack()
        await until { self.units().count == 3 }
        XCTAssertEqual(units(), all)
        XCTAssertEqual(session.score.selectionModel.phrases?.units.map(\.name), ["", "тема", ""])
        XCTAssertNil(session.told.notice)
    }

    /// The piece's last bar chosen whole ends after its last note, where the piece does: the phrase made of it is that
    /// place's own phrase, for the panel, for the name and for the steps, not a place that runs over it.
    func testTheLastBarChosenPastThePiecesEndIsItsPhrase() throws {
        var phrases = try XCTUnwrap(session.score.selectionModel.phrases)
        let last = try XCTUnwrap(phrases.units.last)
        phrases.unmarked = nil
        let chosen = ScoreSelection(onset: last.onset, end: last.end + 480, firstBar: last.firstBar, lastBar: last.lastBar)
        XCTAssertEqual(phrases.inPiece(chosen.onset..<chosen.end), last.onset..<last.end)
        XCTAssertEqual(PolkaPlacePhrase(of: phrases.inPiece(chosen.onset..<chosen.end), among: phrases.units), .own(last))
        XCTAssertEqual(phrases.unit(selected: chosen), last)
        XCTAssertNil(phrases.unit(enclosing: chosen))
        XCTAssertNotNil(phrases.place(selected: chosen.onset..<chosen.end))
        XCTAssertEqual(phrases.inPiece(0..<last.onset), 0..<last.onset, "a place inside the piece is as it is")
    }
}
