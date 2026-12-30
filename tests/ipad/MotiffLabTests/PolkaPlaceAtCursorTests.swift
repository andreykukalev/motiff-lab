import Combine
import XCTest

@testable import MotiffLab

/// What the shelf's middle offers with no place chosen (PolkaPlaceAtCursor; issue #1217; canvas PS-01, PS-07) and where
/// its arrows lead (PolkaPhraseArrows) on the kit's piece with its three phrases: the offer follows the cursor through the
/// whole piece, changes only at a phrase's or a line's edge and never asks the page as the cursor moves; the arrows are
/// counted from the phrase offered, else from the place.
@MainActor
final class PolkaPlaceAtCursorTests: XCTestCase {
    private let page = DrawnScorePage()

    /// The kit's piece, whose page has drawn `most` bars on a line.
    private func opened(barsOnALine most: Int = 4) async throws -> OpenedKitSession {
        let kit = try await OpenedKitSession.open()
        layOut(kit.session, barsOnALine: most)
        kit.session.score.scorePage = page
        kit.session.score.shown = true
        return kit
    }

    private func layOut(_ session: PolkaPieceSession, barsOnALine most: Int) {
        page.bars = session.player.barBeats.bars.enumerated().map { index, bar in
            ["tick": bar.start, "left": 0.0, "right": 100.0, "top": 0.0, "bottom": 50.0, "line": index / most]
        }
    }

    private func move(_ session: PolkaPieceSession, to tick: Double) async {
        session.player.apply(.place(tick))
        await until { abs(session.player.tick - tick) < 1 }
    }

    private func line(_ session: PolkaPieceSession) -> Range<Double>? {
        guard case .place(.line(let ticks)) = session.phrases.atCursor.found else { return nil }
        return ticks
    }

    /// The whole piece passed an eighth at a time, as the sound passes it.
    func testTheOfferChangesOnlyAtTheEdgesAndThePageIsAskedOnce() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let session = kit.session
        let end = try XCTUnwrap(session.player.barBeats.bars.last?.end)
        await move(session, to: try XCTUnwrap(kit.units.last).end)
        await until { self.line(session) != nil }
        XCTAssertNotNil(line(session), "after the last own phrase: the line")
        XCTAssertEqual(page.asked, 1)
        await move(session, to: 0)

        var told: [PolkaPlaceAtCursor.Found] = []
        let following = session.phrases.atCursor.$found.sink { told.append($0) }
        var expected: [PolkaPlaceAtCursor.Found] = []
        let bars = await PolkaPieceBarFrame.all(in: session.score)
        for tick in stride(from: 0.0, to: end, by: 240) {
            await move(session, to: tick)
            let place = session.score.selectionModel.phrases?.whole(at: tick).map(PolkaPlaceAtCursor.Place.phrase)
                ?? PolkaPlaceAtCursor.line(at: tick, bars: bars, beats: session.player.barBeats).map(PolkaPlaceAtCursor.Place.line)
            let found = place.map(PolkaPlaceAtCursor.Found.place) ?? .nothing
            if expected.last != found { expected.append(found) }
        }
        following.cancel()
        XCTAssertEqual(told, expected, "one change at each edge and none between them")
        XCTAssertEqual(Array(told.prefix(3)), kit.units.map { .place(.phrase(PhrasePlace(unit: $0))) })
        XCTAssertEqual(page.asked, 2, "asked once by the test, never by the cursor")
    }

    func testAnotherLayoutHasOtherLinesAndTheTouchChoosesExactlyTheLineOffered() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let session = kit.session
        await move(session, to: try XCTUnwrap(kit.units.last).end)
        await until { self.line(session) != nil }
        let before = try XCTUnwrap(line(session))

        // The notes smaller, two bars on a line: the page laid out anew.
        layOut(session, barsOnALine: 2)
        session.score.shown = false
        session.score.shown = true
        await until { self.line(session) != before }
        let offered = try XCTUnwrap(line(session))
        XCTAssertNotEqual(offered, before)

        session.offers.noPlace.choose(offered)
        await until { session.score.selectionModel.selection != nil }
        let chosen = try XCTUnwrap(session.score.selectionModel.selection)
        XCTAssertEqual(session.address(of: chosen).text, session.player.barBeats.address(of: offered)?.text)
        XCTAssertNotEqual(session.player.state, .playing, "no sound")
    }

    /// Behaviour 4.4.3: of a line longer than the 32 bars a place may hold, its first 32, wherever on it the cursor stands.
    func testALineLongerThanAPlaceMayBeOffersItsFirstBars() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let beats = kit.session.player.barBeats
        layOut(kit.session, barsOnALine: 40)
        let bars = await PolkaPieceBarFrame.all(in: kit.session.score)
        let offered = beats.bars[0].start..<beats.bars[32].start
        XCTAssertEqual(PolkaPlaceAtCursor.line(at: beats.bars[2].start, bars: bars, beats: beats), offered)
        XCTAssertEqual(PolkaPlaceAtCursor.line(at: beats.bars[36].start, bars: bars, beats: beats), offered)
    }

    func testTheArrowsCountFromThePhraseOfferedAndFromThePlace() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let session = kit.session
        let own = kit.units.map { PhrasePlace(unit: $0) }
        let arrows = session.phrases.arrows
        let last = PolkaPhraseArrows.Leads.nowhere(why: session.text["polkaPiece.lastPhrase"])
        let first = PolkaPhraseArrows.Leads.nowhere(why: session.text["polkaPiece.firstPhrase"])

        await move(session, to: own[1].span.lowerBound + 480)
        await until { arrows.after == .to(own[2]) }
        XCTAssertEqual(arrows.before, .to(own[0]), "inside phrase 2: «‹ 1» and «3 ›», PS-01")
        XCTAssertEqual(arrows.after, .to(own[2]))

        session.phrases.choose(own[2])
        await until { arrows.after == last }
        XCTAssertEqual(arrows.after, last)
        XCTAssertEqual(arrows.before, .to(own[1]))
        arrows.go(after: true)
        await until { session.notice?.text == session.text["polkaPiece.lastPhrase"] }
        XCTAssertEqual(session.notice?.text, session.text["polkaPiece.lastPhrase"], "a pale arrow says why")
        XCTAssertEqual(session.phrases.place, own[2], "and changes nothing")

        session.phrases.choose(own[0])
        await until { arrows.before == first }
        XCTAssertEqual(arrows.before, first)
        XCTAssertEqual(arrows.after, .to(own[1]))
    }

    /// The kit's piece with phrase 4 of more than the 32 bars a place may hold and a phrase after it; `split` divides
    /// phrase 4 before the bar at that index.
    private func withALongPhrase(_ kit: OpenedKitSession, split: Int? = nil) async throws -> PiecePhrases {
        let session = kit.session
        let bars = session.player.barBeats.bars
        let edits = bars.dropFirst(52).prefix(2).map { #"{"start": \#(Int($0.start))}"# }
            + (split.map { [#"{"split": \#(Int(bars[$0].start))}"#] } ?? [])
        for edit in edits { _ = MusicCore.call(piece: session.piece.id, "phrases.edit", edit) }
        await session.score.selectionModel.loadPhrases(of: session.piece.id)
        return try XCTUnwrap(session.score.selectionModel.phrases)
    }

    /// The 32 bars a place may hold are not the end of a phrase: the arrow still leads to it, and on from it.
    func testAnArrowLeadsToAPhraseLongerThanAPlaceMayBe() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let session = kit.session
        let own = try await withALongPhrase(kit).units.map { PhrasePlace(unit: $0) }
        XCTAssertEqual(own.count, 5)
        XCTAssertLessThan(own[3].span.upperBound, own[3].ticks.upperBound, "phrase 4 is longer than a place")

        let arrows = session.phrases.arrows
        session.phrases.choose(own[2])
        await until { arrows.after == .to(own[3]) }
        XCTAssertEqual(arrows.after, .to(own[3]))
        session.phrases.choose(own[3])
        await until { arrows.after == .to(own[4]) }
        XCTAssertEqual(arrows.after, .to(own[4]))
        XCTAssertEqual(arrows.before, .to(own[2]))
        session.phrases.choose(own[4])
        await until { arrows.before == .to(own[3]) }
        XCTAssertEqual(arrows.before, .to(own[3]))
    }

    /// E-shelf26-10: phrase 4 and its first part, both longer than a place, are one and the same place: from it «›» leads
    /// to the second part and only from there to phrase 5, so no bar is passed over.
    func testAnArrowPassesNoPartOfAPhraseLongerThanAPlaceMayBe() async throws {
        let kit = try await opened()
        defer { kit.close() }
        let session = kit.session
        let phrases = try await withALongPhrase(kit, split: 50)
        let long = PhrasePlace(unit: phrases.units[3])
        let parts = long.unit.parts.map { PhrasePlace(unit: long.unit, part: $0) }
        XCTAssertEqual(parts.count, 2)
        XCTAssertEqual(parts[0].span, long.span, "the same first 32 bars")

        let arrows = session.phrases.arrows
        session.phrases.choose(parts[0])
        await until { arrows.after == .to(parts[1]) }
        XCTAssertEqual(arrows.after, .to(parts[1]))
        XCTAssertEqual(arrows.before, .to(PhrasePlace(unit: phrases.units[2])))
        session.phrases.choose(parts[1])
        await until { arrows.after == .to(PhrasePlace(unit: phrases.units[4])) }
        XCTAssertEqual(arrows.after, .to(PhrasePlace(unit: phrases.units[4])))
        XCTAssertEqual(arrows.before, .to(parts[0]))
    }

    func testWithNoOwnPhrasesTheArrowsSaySo() {
        let session = PolkaPieceSession(piece: OpenPiece(id: -1, title: "None", pages: [], timemap: ""))
        session.wire()
        let none = PolkaPhraseArrows.Leads.nowhere(why: session.text["polkaPiece.noOwnPhrases"])
        XCTAssertEqual(session.phrases.arrows.before, none)
        XCTAssertEqual(session.phrases.arrows.after, none)
    }

    /// The canvas's words, and VoiceOver's: «Фраза 2. Взять в работу» (PS-01).
    func testTheWordsOfWhatIsOffered() {
        let (russian, english) = (UIText.of("ru"), UIText.of("en"))
        XCTAssertEqual(russian["polkaPiece.line"], "Строка")
        XCTAssertEqual(english["polkaPiece.line"], "Line")
        XCTAssertEqual(russian.format("polkaPiece.place.take", "Фраза 2"), "Фраза 2. Взять в работу")
        XCTAssertEqual(russian.format("polkaPiece.line.spoken", "такты 9–17"), "Строка, где курсор: такты 9–17")
        XCTAssertEqual(russian.format("polkaPiece.tempo.upTo", "144"), "до 144")
    }
}
