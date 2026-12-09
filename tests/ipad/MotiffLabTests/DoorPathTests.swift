import XCTest
@testable import MotiffLab

/// The one door to open next (v1.15 doors, part 4, E-doors-11): filled only once the selection has sounded whole, the
/// first door not yet opened for it; a new selection starts over, and a place worked at before starts from the doors passed
/// there, kept with the piece through music-core (v1.16 path memory, decision record 0040).
@MainActor
final class DoorPathTests: XCTestCase {
    private let span = 1920.0..<3840.0

    private func heard(_ ticks: [Double], playing: Bool = true) -> Bool {
        var hearing = WholeHearing(span)
        for tick in ticks { hearing.hear(tick, playing: playing) }
        return hearing.heard
    }

    func testASpanIsHeardWholeFromItsStartToItsEnd() {
        XCTAssertTrue(heard(stride(from: 1920.0, through: 3800, by: 30).map { $0 }), "played from its start to its end")
        XCTAssertFalse(heard(stride(from: 1920.0, through: 3000, by: 30).map { $0 }), "stopped half way")
        XCTAssertFalse(heard(stride(from: 2500.0, through: 3800, by: 30).map { $0 }), "begun in its middle")
        XCTAssertFalse(heard(stride(from: 1920.0, through: 3800, by: 30).map { $0 }, playing: false), "not playing")
        XCTAssertTrue(heard([1930, 2500, 3200, 3690, 1950]), "Цикл came round from its end to its start")
        XCTAssertTrue(heard([2600, 3700, 1925, 2800, 3750]), "begun in its middle, then round once whole")
        XCTAssertFalse(heard([1930, 2500, 2300, 3000, 3750]), "moved back by hand half way: listening starts over")
        XCTAssertTrue(heard([1930, 2900, 3900]), "played on past its end")
    }

    func testTheFirstDoorNotOpenedIsFilledOnceHeard() {
        let doors: [SelectionActions.Action] = [.howToPlay, .understand, .own, .next]
        XCTAssertNil(DoorPath.emphasised(doors, heard: false, opened: [], tried: false), "nothing before the selection sounded whole")
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: [], tried: false), .howToPlay)
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: [.howToPlay, .own], tried: false), .understand)
        XCTAssertNil(DoorPath.emphasised(doors, heard: true, opened: Set(doors), tried: false), "every door opened")
    }

    /// «Сам» (v1.18, plan defaults 2 and 4): advised only on a piece where it was passed; once the notes were opened after
    /// it, «Как сыграть» is filled, the selection heard whole or not.
    func testTryFirstIsAdvisedOnlyWhereItWasPassed() {
        let doors: [SelectionActions.Action] = [.tryFirst, .howToPlay, .understand, .own, .next]
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: [], tried: false), .howToPlay, "never passed: as in 1.16")
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: [], tried: true), .tryFirst)
        XCTAssertEqual(DoorPath.emphasised(doors, heard: false, opened: [.tryFirst], tried: true), .howToPlay)
        let path = DoorPath()
        path.start(ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: 5, lastBar: 8))
        XCTAssertFalse(path.tried)
        path.open(.tryFirst)
        XCTAssertTrue(path.tried, "passed here: the piece was tried")
    }

    func testANewSelectionStartsOver() {
        let path = DoorPath()
        let selection = ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: 5, lastBar: 8)
        path.start(selection)
        for tick in stride(from: 1920.0, through: 3800, by: 30) { path.hear(tick, playing: true) }
        path.open(.howToPlay)
        XCTAssertTrue(path.heard)
        XCTAssertEqual(path.opened, [.howToPlay])
        path.start(selection)
        XCTAssertTrue(path.heard, "the same selection told again keeps its path")
        path.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 9, lastBar: 12))
        XCTAssertFalse(path.heard, "a new selection: not heard yet")
        XCTAssertEqual(path.opened, [], "and no door opened for it")
    }

    /// The path memory (E-path-5, E-path-7): each door opened and the place heard whole are kept with the piece through
    /// music-core; the same place selected again, on another visit too, starts from them, its next door filled.
    func testAPlaceWorkedBeforeStartsFromTheDoorsPassedThere() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let path = DoorPath()
        await path.load(PieceCore(piece: piece.id), keeping: true)
        XCTAssertEqual(path.memory?.places, [], "a piece never worked on remembers nothing")
        var added = 0
        path.placesAdded = { added += 1 }

        let selection = ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: 5, lastBar: 8)
        path.start(selection)
        path.open(.howToPlay)
        path.open(.map)
        for _ in 0..<100 where path.memory?.places.isEmpty != false { try await Task.sleep(for: .milliseconds(20)) }
        let place = try XCTUnwrap(path.memory?.latestPlace, "the door kept with the piece")
        XCTAssertEqual(place.span, span)
        XCTAssertEqual(place.doors, ["howToPlay"], "the piece's own doors are not kept")
        XCTAssertFalse(place.name.isEmpty, "named by music-core")
        XCTAssertEqual(added, 1, "the phrases' dots told once")

        for tick in stride(from: 1920.0, through: 3800, by: 30) { path.hear(tick, playing: true) }
        for _ in 0..<100 where path.memory?.latestPlace?.last != "listen" { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(path.memory?.latestPlace?.doors, ["listen", "howToPlay"], "heard whole: kept too")
        XCTAssertEqual(added, 1, "the same place: no new dot")

        let tomorrow = DoorPath()
        await tomorrow.load(PieceCore(piece: piece.id), keeping: true)
        tomorrow.start(selection)
        XCTAssertTrue(tomorrow.heard, "heard whole there before")
        XCTAssertEqual(tomorrow.opened, [.howToPlay])
        XCTAssertEqual(DoorPath.emphasised([.howToPlay, .understand, .own, .next], heard: tomorrow.heard, opened: tomorrow.opened, tried: tomorrow.tried), .understand)
        tomorrow.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 9, lastBar: 12))
        XCTAssertFalse(tomorrow.heard, "another place starts over")
        XCTAssertEqual(tomorrow.opened, [])
        XCTAssertFalse(tomorrow.tried, "«Сам» passed nowhere")

        // «Сам» passed at one place: the piece was tried at every other place too, as music-core's `path` says (`tried`).
        path.open(.tryFirst)
        for _ in 0..<100 where path.memory?.tried != true { try await Task.sleep(for: .milliseconds(20)) }
        let later = DoorPath()
        await later.load(PieceCore(piece: piece.id), keeping: true)
        later.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 9, lastBar: 12))
        XCTAssertEqual(later.opened, [])
        XCTAssertTrue(later.tried, "music-core's answer, not passed here")
    }

    /// Nothing is kept where the piece keeps no path: a view only shown over it (no core) or a project open read-only.
    func testAViewOnlyShownOrAProjectOpenReadOnlyKeepsNoStep() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "en", title: example.title).get()
        defer { _ = MusicCore.close(piece: piece.id) }
        let readOnly = DoorPath()
        await readOnly.load(PieceCore(piece: piece.id), keeping: false)
        let shown = DoorPath()
        await shown.load(nil, keeping: true)
        XCTAssertNil(shown.memory)
        for path in [readOnly, shown] {
            path.start(ScoreSelection(onset: span.lowerBound, end: span.upperBound, firstBar: 5, lastBar: 8))
            path.open(.understand)
            XCTAssertEqual(path.opened, [.understand], "the door still counts for this visit")
        }
        try await Task.sleep(for: .milliseconds(200))
        let answer = await PieceCore(piece: piece.id).path(language: "en")
        XCTAssertEqual(answer.value?.places, [], "nothing kept")
    }

    /// The «Продолжить» card's line (E-path-8): the place passed last as music-core names it, the door passed and the next;
    /// each `path.step` and `path` answer (tests/contracts/facade-answers/path.json) decodes.
    func testTheCardLineSaysThePlaceItsLastDoorAndTheNext() throws {
        let answers = try FacadeAnswerFixturesTests.answers("path")
        XCTAssertEqual(answers.count, 3)
        let read = try answers.map { try XCTUnwrap(FacadeAnswer.decode(PathAnswer.self, $0.text, of: "path")) }
        XCTAssertEqual(read[0].places.map(\.doors), [["howToPlay"]])
        let memory = read[2]
        XCTAssertEqual(memory.places.map(\.span), [0..<2880, 2880..<6000])
        XCTAssertEqual([memory.latestPlace?.last, memory.latestPlace?.next, memory.latestPlace?.short], ["listen", "howToPlay", "middle of A"])
        XCTAssertEqual(memory.latestPlace?.name, "Middle of section A")
        XCTAssertEqual(memory.latestPlace?.nameInLine, "middle of section A", "said after «Continue ·» by VoiceOver")
        XCTAssertEqual(DoorPath.cardLine(memory, UIText(language: "en")), "Middle of section A: listened. Next: how to play")
        XCTAssertEqual(DoorPath.cardLine(nil, UIText(language: "en")), "", "nothing kept: no line")
        let russian = UIText(language: "ru")
        XCTAssertEqual(russian.format("path.line", "Середина раздела A", russian["path.done.howToPlay"], russian["path.door.understand"]),
                       "Середина раздела A: разбирали, как сыграть. Дальше — понять")
        // «Своё» and «Дальше» passed last read as what was done there, never «…: своё.» (the review of 2026-12-08).
        XCTAssertEqual(russian.format("path.line", "Середина раздела A", russian["path.done.own"], russian["path.door.next"]),
                       "Середина раздела A: сделали своё. Дальше — следующие такты")
        XCTAssertEqual(russian.format("path.lineDone", "Середина раздела A", russian["path.done.next"]), "Середина раздела A: перешли дальше.")
        let english = UIText(language: "en")
        XCTAssertEqual(english.format("path.lineDone", "Middle of section A", english["path.done.own"]), "Middle of section A: made it yours.")
        XCTAssertEqual(english["path.door.own"], "make it yours", "the door's own name, «Make it yours»")
        // v1.18: «Сам» passed last, the plan's line.
        XCTAssertEqual(russian.format("path.line", "Середина раздела A", russian["path.done.tryFirst"], russian["path.door.howToPlay"]),
                       "Середина раздела A: пробовали сами. Дальше — как сыграть")
    }
}
