import XCTest

@testable import MotiffLab

/// A draft's sheet (canvas DR-21, DR-22; brief 4.10): its rows in words, from what music-core answers on the example piece
/// (tests/contracts/facade-answers/drafts.tries.json), and where the sound goes from one row to another.
@MainActor
final class PolkaDraftTests: XCTestCase {
    private let text = UIText(language: "en")

    private func answer<Answer: Decodable>(_ index: Int, _ call: String) throws -> Answer {
        try XCTUnwrap(FacadeAnswer.decode(Answer.self, FacadeAnswerFixturesTests.answers("drafts.tries")[index].text, of: call))
    }

    /// Nothing changed: ordinary notes of one row, «Проба 1».
    private func plain() throws -> DraftLanesAnswer { try answer(1, "drafts.lanes") }

    /// What is written, a try in its bars and one twice as long.
    private func compared() throws -> DraftLanesAnswer { try answer(4, "drafts.lanes") }

    func testNothingChangedYetIsOneRow() throws {
        let lanes = try plain()
        XCTAssertTrue(lanes.plain)
        let rows = PolkaDraftRow.rows(of: lanes, text)
        XCTAssertEqual(rows.map(\.title), ["Try 1"])
        XCTAssertEqual(rows.first?.detail, "as written so far")
        XCTAssertEqual(rows.first?.size, "4 × 3/8")
        XCTAssertEqual(PolkaDraftPlace.bars(of: lanes.written).text, "1–4")
    }

    func testWhatIsWrittenStandsOverTheTries() throws {
        let rows = PolkaDraftRow.rows(of: try compared(), text)
        XCTAssertEqual(rows.map(\.title), ["As written", "Try 1", "Slow"])
        XCTAssertEqual(rows.map(\.number), [nil, 1, 2])
        XCTAssertEqual(rows.map(\.own), [false, false, true], "the musician's own name is in their hand")
        XCTAssertEqual(rows.map(\.apart), [false, false, true])
        XCTAssertEqual(rows.map(\.detail), ["1–4", "left hand in chords, an octave up", "twice as long"])
        XCTAssertEqual(rows[1].spoken, "Try 1, left hand in chords, an octave up, 4 bars, 3/8, the length is as in the piece")
        XCTAssertTrue(rows[2].spoken.contains("The piece has 4 × 3/8 here"), "a try that cannot stand in the piece says why")
    }

    func testEachRowHasItsNotes() throws {
        let rows = PolkaDraftRow.rows(of: try compared(), text)
        let notes: DraftNotationAnswer = try answer(5, "drafts.notation")
        XCTAssertEqual(notes.rows.map(\.variant), rows.map(\.variant))
        XCTAssertEqual(notes.rows.map(\.document), [0, 0, 1], "a row at a pace of its own is engraved apart")
        XCTAssertEqual(notes.documents.count, 2)
        let shown = rows[1].shown(notes.rows[1], edited: ["n_0003"], text)
        XCTAssertEqual(shown.edited, [notes.rows[1].ids + "n_0003"])
        XCTAssertEqual(shown.play, "Play: Try 1")
        XCTAssertEqual(shown.onsets, notes.rows[1].onsets)
        XCTAssertFalse(shown.written)
    }

    /// «•••» of a try offers only what does something with it, and VoiceOver says just that.
    func testATrysMenuOffersWhatItCanDo() throws {
        let rows = PolkaDraftRow.rows(of: try compared(), text), only = try XCTUnwrap(PolkaDraftRow.rows(of: try plain(), text).first)
        XCTAssertEqual(rows.map(\.actions), [[], [.name, .copy, .back, .remove], [.name, .copy, .back, .remove]])
        XCTAssertEqual(only.actions, [.name, .copy], "not changed yet, it is the draft's own music")
        let notes: DraftNotationAnswer = try answer(5, "drafts.notation")
        XCTAssertEqual(rows[0].shown(notes.rows[0], edited: [], text).more, "")
        XCTAssertEqual(rows[1].shown(notes.rows[1], edited: [], text).more, "Try 1: name, new try from it, back to what is written, delete")
    }

    /// The panel «Изменить пробу» has words for every pattern and rhythm music-core offers.
    func testEveryChangeOfferedHasItsWords() throws {
        let offers = try XCTUnwrap((try answer(6, "drafts.tryOffers") as DraftTryOffersAnswer).offers)
        XCTAssertEqual(offers.patterns.filter(\.chosen).map(\.change), ["leftChords"])
        XCTAssertEqual(offers.octave.by, 1)
        for language in ["ru", "en"] {
            let text = UIText(language: language)
            let keys = offers.patterns.map { "polkaDraft.pattern.\($0.change)" } + offers.rhythms.flatMap { ["polkaDraft.rhythm.\($0.change)", "polkaDraft.rhythm.\($0.change).now"] }
            for key in keys { XCTAssertNotEqual(text[key], key, language) }
        }
    }

    /// Nothing of a row a later build made can be changed: the answer has why and nothing more.
    func testARowThatCannotBeChangedSaysWhy() throws {
        let told = try JSONDecoder().decode(DraftTryOffersAnswer.self, from: Data(#"{"draft":"d","place":"p","variant":"v","reason":"why"}"#.utf8))
        XCTAssertEqual(told.reason, "why")
        XCTAssertNil(told.offers)
    }

    /// The sound goes on at the same bar in a row of the same bars, and has no such place in one at a pace of its own.
    func testTheSoundKeepsItsPlaceFromRowToRow() throws {
        let rows = PolkaDraftRow.rows(of: try compared(), text)
        XCTAssertEqual(rows[0].tick(900, in: rows[1]), 900)
        XCTAssertNil(rows[1].tick(900, in: rows[2]))
        XCTAssertNil(rows[2].tick(900, in: rows[0]))
    }

    /// Bars of another length of the same row's: the same part of the bar.
    func testTheSoundKeepsItsPlaceInABarOfAnotherLength() throws {
        func row(_ length: Int) -> PolkaDraftRow {
            let bars = [0, 1].map { DraftLanesAnswer.Bar(number: $0 + 1, onset: $0 * length, end: ($0 + 1) * length, meter: [3, 8], at: $0 * 720, atEnd: ($0 + 1) * 720) }
            return PolkaDraftRow(variant: "v", number: 1, title: "", own: false, detail: "", size: "", end: 2 * length, bars: bars, differences: [], apart: false, spoken: "")
        }
        XCTAssertEqual(row(720).tick(1080, in: row(1440)), 2160)
        XCTAssertEqual(row(1440).tick(2160, in: row(720)), 1080)
    }

    /// A row music-core cannot open does not sound under its name: the shelf says so.
    func testARowThatCannotBeReadSaysSo() async throws {
        let sound = PolkaDraftSound(piece: -1, draft: "d_0001")
        sound.turn(to: PolkaDraftChoice.Asked(row: try XCTUnwrap(PolkaDraftRow.rows(of: try plain(), text).first)), of: "pl_0001", plays: true)
        for _ in 0..<200 where !sound.failed { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(sound.waits(text), text["polkaPiece.soundFailed"])
        XCTAssertFalse(sound.playing)
        sound.close()
    }

    /// The middle of the shelf: a try by its number, one the musician named by the name over its number.
    func testTheShelfNamesTheRow() throws {
        let rows = PolkaDraftRow.rows(of: try compared(), text), bars = BarSpan(1, 4)
        XCTAssertEqual(PolkaDraftShelf.place(of: rows[0], bars: bars, text), .bars(name: "As written", bars: "1–4"))
        XCTAssertEqual(PolkaDraftShelf.place(of: rows[1], bars: bars, text), .bars(name: "Try 1", bars: "1–4"))
        XCTAssertEqual(PolkaDraftShelf.place(of: rows[2], bars: bars, text), .phrase(name: "Slow", bars: "try 2 · 1–4"))
    }

    /// «2 пробы · взят 7 декабря»; a draft whose day is not known says only its tries.
    func testAListedDraftSaysItsTriesAndItsDay() throws {
        let made = try XCTUnwrap(VersionEntry.date("2026-12-07T10:00:00.0000000+00:00"))
        func line(_ made: Date?, tries: Int) -> String {
            let draft = SourceLayers.Draft(id: "d_0001", name: "Theme", caption: "", places: 1, shelf: 0, madeAt: made)
            return PolkaDraftListRow.line(PolkaDrafts.Listed(draft: draft, bars: nil, tries: tries), now: made ?? Date(), zone: .gmt, UIText(language: "ru"))
        }
        XCTAssertEqual(line(made, tries: 2), "2 пробы · взят 7 декабря")
        XCTAssertEqual(line(nil, tries: 1), "1 проба")
    }

    /// Ordinary notes fill the sheet and break into lines; rows to compare are one strip.
    func testOnlyOrdinaryNotesBreakIntoLines() {
        let plain = DraftEngraver.options(plain: true, width: 1194), strip = DraftEngraver.options(plain: false, width: 1194)
        XCTAssertEqual(plain["breaks"] as? String, "auto")
        XCTAssertEqual(plain["pageWidth"] as? Int, 2 * (1194 - 2 * 32))
        XCTAssertEqual(strip["breaks"] as? String, "none")
        XCTAssertNil(strip["pageWidth"])
    }
}
