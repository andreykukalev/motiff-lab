import XCTest

@testable import MotiffLab

/// SEL-05, SEL-07, VIEW-17, VIEW-23, INS-01, INS-03 and MAP-03 as the plan of 1.18 «Сначала сам» changed or added them
/// (docs/ux-baseline.md; `versions/v1.18-plan.md`, items 1 to 7 and defaults 2, 4, 8 and 9, Andrei's «Да, начинать сейчас» of
/// 2026-12-08 20:52 UTC; built by the lanes closed and self, #977): the door «Сам» first and none on a guitar version, the
/// closed notes owned by the selection, the lens «Сам» first among the chips while the notes are closed, its words and its
/// hints in their order, the door passed only by «Открыть ноты» and kept with the piece, and the «Продолжить» card's line,
/// in Russian, through their rules over the real music-core and the kit's piece. What the page hides (the node tests
/// `closed-notes.test.mjs` and `page-closed.test.mjs`), the lens drawn and what its buttons play are the device's.
@MainActor
final class TryFirstBaselineTests: XCTestCase {
    private let russian = UIText(language: "ru")
    private var opened: [Int32] = []

    override func tearDown() async throws {
        for piece in opened { MusicCore.close(piece: piece) }
        opened = []
    }

    /// SEL-05: «Сам» is the first of the selection's doors over notes, none on a guitar version, on a view shown over the
    /// piece or on a draft's view (E-self-1); its word «Сам».
    func testSEL05TryFirstIsTheFirstDoorOverNotesAndNoneOnAGuitarVersion() {
        let notes = SelectionActions.offered(viewOnly: false, notes: true, guitar: false)
        XCTAssertEqual(SelectionActions.doors(offered: notes, key: false, draft: false, guitar: false).first, .tryFirst)
        let guitar = SelectionActions.offered(viewOnly: false, notes: true, guitar: true)
        XCTAssertFalse(SelectionActions.doors(offered: guitar, key: true, draft: true, guitar: true).contains(.tryFirst), "a guitar version")
        let shownOver = SelectionActions.offered(viewOnly: true, notes: true, guitar: false)
        XCTAssertFalse(SelectionActions.doors(offered: shownOver, key: false, draft: true, guitar: false).contains(.tryFirst),
                       "a view shown over the piece")
        XCTAssertFalse(SelectionActions.doors(offered: shownOver, key: false, draft: false, guitar: false).contains(.tryFirst), "a draft's view")
        XCTAssertEqual(russian["doors.tryFirst"], "Сам")
        XCTAssertEqual(russian["term.lens.tryFirst"], "Сам", "the lens's chip says the door's word")
    }

    /// VIEW-23 and VIEW-17: the closed notes belong to the selection: one hand closes that hand's notes, «Открыть ноты» shows
    /// every note, the stretch kept for «Закрыть снова»; another selection, none and concert mode open them and forget them.
    /// VoiceOver's word for a bar with closed notes.
    func testVIEW23TheClosedNotesBelongToTheSelection() async {
        let selection = ScoreSelection(onset: 960, end: 2400, firstBar: 2, lastBar: 3, noteIds: ["n1", "n2", "n3"])
        let notes = ClosedNotes()
        let read: [ClosedNotes.Note] = [.init(id: "n1", onset: 960, right: true), .init(id: "n2", onset: 1440, right: true),
                                        .init(id: "n3", onset: 960, right: false)]
        notes.read = { read }
        notes.close(selection, hands: .right)
        for _ in 0..<20 where !notes.handsOffered { await Task.yield() }
        XCTAssertTrue(notes.handsOffered, "both hands in the stretch: the choice of hands is offered")
        XCTAssertEqual(notes.hidden, ["n1", "n2"], "the right hand closed alone")
        notes.open()
        XCTAssertEqual(notes.hidden, [], "«Открыть ноты»")
        XCTAssertEqual(notes.span, 960..<2400, "kept for «Закрыть снова»")
        notes.close(selection, hands: notes.hands)
        XCTAssertEqual(notes.hidden, ["n1", "n2"], "«Закрыть снова»: the same hand")
        XCTAssertEqual(russian["closed.label"], "Ноты закрыты")

        let workspace = ScoreWorkspace(piece: OpenPiece(id: 7, title: "Nocturne", pages: [], timemap: ""))
        let opening: [(String, () -> Void)] = [
            ("another selection", { workspace.selectionChanged(ScoreSelection(onset: 0, end: 3840, firstBar: 1, lastBar: 2)) }),
            ("no selection", { workspace.selectionChanged(nil) }),
            ("concert mode (VIEW-17)", { workspace.concertChanged(true) }),
        ]
        for (what, open) in opening {
            workspace.closedNotes.close(selection, hands: .both)
            XCTAssertNotNil(workspace.closedNotes.span, "closed before \(what)")
            open()
            XCTAssertNil(workspace.closedNotes.span, "\(what) opens them")
            XCTAssertEqual(workspace.closedNotes.hidden, [])
        }
        workspace.concertChanged(false)
    }

    /// INS-01 and INS-03: «Сам» is the first chip, before «Как сыграть», only while the notes are closed; music-core's hints
    /// for bars 4–12 of the kit's piece, «Ритм» and «В ролле» always among them; the hints' names in their order, the lens's
    /// first line, its rows before and after «Открыть ноты», and the quiet line past eight bars.
    func testINS03TheLensTryFirstItsHintsAndItsWords() async throws {
        let example = try XCTUnwrap(KitPiece.example, "the kit's piece is bundled with the tests")
        let answer = try XCTUnwrap(facadeObject(MusicCore.open(fileName: example.fileName, data: example.data, request: #"{"language": "ru"}"#)))
        let piece = Int32(answer["piece"] as? Int ?? 0)
        XCTAssertGreaterThan(piece, 0, "\(answer)")
        opened.append(piece)
        let selection = try XCTUnwrap(ScoreSelection(answer: MusicCore.call(piece: piece, "select", #"{"bars": {"first": 4, "last": 12}}"#)))
        let insights = InsightsController()
        await insights.load(piece: piece, selection: selection)
        let understanding = try XCTUnwrap(insights.understanding, "music-core understood bars 4–12")
        var closed = false
        insights.closedShown = { closed }
        XCTAssertFalse(insights.lenses.contains(TryFirst.lens), "nothing closed: no «Сам»")
        XCTAssertEqual(insights.lenses.first, HowToPlay.lens)
        closed = true
        XCTAssertEqual(Array(insights.lenses.prefix(2)), [TryFirst.lens, HowToPlay.lens], "INS-01: «Сам» first, then «Как сыграть»")

        let offered = TryFirst.hints(understanding, closed: nil)
        XCTAssertTrue(offered.contains(.rhythm) && offered.contains(.roll), "«Ритм» and «В ролле» always")
        XCTAssertFalse(offered.contains(.right) || offered.contains(.left), "no hand's notes where the hands are not offered")
        XCTAssertEqual(offered, TryFirst.Hint.allCases.filter { offered.contains($0) }, "the ladder's order")
        XCTAssertEqual(TryFirst.Hint.allCases.map { TryFirst.title($0, russian) },
                       ["Куда идёт мелодия", "Ритм", "Первая нота", "Тональность и дом", "Аккорды", "Из каких кусков", "Сначала проще",
                        "В ролле", "Правая рука", "Левая рука"])

        XCTAssertEqual(russian["self.advice"], "Послушайте, не играя, и напойте. Потом ищите на клавишах. Ошибаться здесь нормально")
        XCTAssertEqual(["self.whole", "howto.slowly", "howto.right", "howto.left"].map { russian[$0] }, ["Целиком", "Медленно", "Правая", "Левая"])
        XCTAssertEqual([russian["self.hands"]] + PlayerHands.allCases.map { russian["self.hands.\($0.rawValue)"] },
                       ["Закрыты", "обе руки", "правая", "левая"])
        XCTAssertEqual(russian["self.open"], "Открыть ноты")
        XCTAssertEqual(["self.theseNotes", "howto.slowlyHere", "self.different", "self.closeAgain"].map { russian[$0] },
                       ["Эти ноты", "Медленно здесь", "Здесь было иначе", "Закрыть снова"])
        XCTAssertEqual(russian["circle.show"], "Показать в нотах", "a drawing hint opened before is drawn only when asked")
        XCTAssertEqual(TryFirst.longBars, 8)
        XCTAssertEqual(russian["self.shorter"], "Легче начать с двух–четырёх тактов")
    }

    /// SEL-07 and MAP-03: the door «Сам» pressed is no step; it is passed by «Открыть ноты», kept with the piece through
    /// music-core, and then «Как сыграть» is filled. «Сам» is filled as the next only on a piece where it was passed: at
    /// another place, heard whole, it is. The «Продолжить» card's line says «…: пробовали сами. Дальше — как сыграть».
    func testSEL07TryFirstIsPassedOnlyByOpenTheNotesAndKeptWithThePiece() async throws {
        let example = try XCTUnwrap(OpenPiece.example, "the example piece is in the app")
        let piece = try await OpenPiece.open(fileName: example.fileName, data: example.data, language: "ru", title: example.title).get()
        opened.append(piece.id)
        let doors: [SelectionActions.Action] = [.tryFirst, .howToPlay, .understand, .own, .next]
        let selection = ScoreSelection(onset: 1920, end: 3840, firstBar: 4, lastBar: 6)
        let path = DoorPath()
        await path.load(PieceCore(piece: piece.id), keeping: true)
        path.start(selection)
        XCTAssertNil(DoorPath.emphasised(doors, heard: path.heard, opened: path.opened, tried: path.tried), "the door pressed, the notes closed: no step")
        for tick in stride(from: 1920.0, through: 3800, by: 30) { path.hear(tick, playing: true) }
        for _ in 0..<100 where path.memory?.latestPlace == nil { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(path.memory?.latestPlace?.doors, ["listen"], "heard whole («Целиком»), «Сам» not yet passed")
        XCTAssertFalse(path.tried)
        XCTAssertEqual(DoorPath.emphasised(doors, heard: path.heard, opened: path.opened, tried: path.tried), .howToPlay,
                       "never tried on this piece: the advice starts with «Как сыграть», as in 1.16")

        path.open(.tryFirst) // «Открыть ноты» (TryFirstRows' `openNotes`)
        for _ in 0..<100 where path.memory?.latestPlace?.doors != ["listen", "tryFirst"] { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(path.memory?.latestPlace?.doors, ["listen", "tryFirst"], "passed, kept with the piece")
        XCTAssertEqual(path.memory?.latestPlace?.next, "howToPlay")
        XCTAssertEqual(path.memory?.tried, true)
        XCTAssertEqual(DoorPath.emphasised(doors, heard: path.heard, opened: path.opened, tried: path.tried), .howToPlay, "then «Как сыграть»")
        let line = DoorPath.cardLine(path.memory, russian)
        XCTAssertTrue(line.hasSuffix(": пробовали сами. Дальше — как сыграть"), line)
        XCTAssertEqual(russian.format("path.line", "Середина раздела A", russian["path.done.tryFirst"], russian["path.door.howToPlay"]),
                       "Середина раздела A: пробовали сами. Дальше — как сыграть")
        XCTAssertEqual(russian["path.door.tryFirst"], "попробовать самим")

        path.start(ScoreSelection(onset: 3840, end: 5760, firstBar: 6, lastBar: 8))
        XCTAssertEqual(path.opened, [], "another place")
        XCTAssertTrue(path.tried, "the piece was tried somewhere")
        XCTAssertEqual(DoorPath.emphasised(doors, heard: true, opened: path.opened, tried: path.tried), .tryFirst, "heard whole: «Сам» is advised")
    }
}
